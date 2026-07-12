#!/bin/bash
# Repo-level build orchestrator for container definitions.
#
# Usage:
#   scripts/build.sh list
#   scripts/build.sh build [--name NAME] [--tag TAG] [--registry REG]
#   scripts/build.sh profiles
#   scripts/build.sh push  --registry REG [--tag TAG]
#   scripts/build.sh clean [--tag TAG]
#
# TAG is "<version>[-<profile>]"; a matching profile (declared in
# containers/<name>/profiles.yaml) resolves to Docker build-args via
# shared/build-profiles/axes.yaml. See docs/build-profiles.md.
#
# Image naming: ${REGISTRY:+$REGISTRY/}agent-sandbox/${NAME}:${TAG}
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONTAINERS_DIR="$REPO_ROOT/containers"

# shellcheck disable=SC1091
. "$REPO_ROOT/scripts/profiles.sh"

# Print one container name per line. Skips the _template reference dir.
discover() {
    find "$CONTAINERS_DIR" -mindepth 2 -maxdepth 2 -name Dockerfile 2>/dev/null \
        | sed "s#$CONTAINERS_DIR/\([^/]*\)/Dockerfile#\1#" \
        | grep -v '^_' \
        | sort
}

image_for() {
    local name="$1" tag="$2" registry="$3"
    echo "${registry:+$registry/}agent-sandbox/${name}:${tag}"
}

cmd_list() {
    echo "Containers:"
    local found=0
    while IFS= read -r name; do
        printf "  - %s\n" "$name"
        found=1
    done < <(discover)
    [ "$found" -eq 0 ] && echo "  (none yet — copy containers/_template to add one)"
    return 0
}

cmd_build() {
    local name="" tag="latest" registry=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --name) name="$2"; shift 2 ;;
            --tag) tag="$2"; shift 2 ;;
            --registry) registry="$2"; shift 2 ;;
            *) echo "build: unknown arg: $1" >&2; exit 1 ;;
        esac
    done

    local names
    if [ -n "$name" ]; then
        names="$name"
    else
        names="$(discover)"
    fi

    [ -z "$names" ] && { echo "no containers to build"; return; }

    local axes="$REPO_ROOT/shared/build-profiles/axes.yaml"
    local n dir img args line
    local build_flags=()
    for n in $names; do
        dir="$CONTAINERS_DIR/$n"
        [ -f "$dir/Dockerfile" ] || { echo "skip: $n (no Dockerfile at $dir)" >&2; continue; }
        img="$(image_for "$n" "$tag" "$registry")"

        args="$(resolve_build_args "$tag" "$dir" "$axes")" \
            || { echo "skip: $n (profile resolve failed)" >&2; continue; }

        build_flags=()
        if [ -n "$args" ]; then
            while IFS= read -r line; do
                [ -n "$line" ] || continue
                build_flags+=( --build-arg "$line" )
            done <<EOF
$args
EOF
        fi

        local dockerfile
        dockerfile="$(select_dockerfile "$dir" "${MIRROR:-}")"
        echo "[build] $img  (profile build-args: ${#build_flags[@]})  dockerfile=$(basename "$dockerfile")  platform=${PLATFORM:-local}  context=$dir"
        if [ -n "${PLATFORM:-}" ]; then
            # Multi-arch requires --push (buildx cannot load >1 platform locally).
            [ -n "$registry" ] || { echo "skip: $n (PLATFORM multi-arch needs --registry)" >&2; continue; }
            # NOTE: guard build_flags expansion for bash 3.2 (empty array under
            # `set -u` raises "unbound variable"); mirror the single-arch pattern.
            if [ "${#build_flags[@]}" -gt 0 ]; then
                docker buildx build --platform "$PLATFORM" -t "$img" -f "$dockerfile" \
                    "${build_flags[@]}" --push "$dir"
            else
                docker buildx build --platform "$PLATFORM" -t "$img" -f "$dockerfile" --push "$dir"
            fi
        elif [ "${#build_flags[@]}" -gt 0 ]; then
            docker build -t "$img" -f "$dockerfile" "${build_flags[@]}" "$dir"
        else
            docker build -t "$img" -f "$dockerfile" "$dir"
        fi
    done
}

# cmd_profiles: for each container that has a profiles.yaml, print
# "<container>: <profile1>, <profile2>, …" (declared names only). yq-free and
# docker-free; resolution of build-args is not part of this command.
cmd_profiles() {
    local name dir profiles_file names line printed=0
    while IFS= read -r name; do
        dir="$CONTAINERS_DIR/$name"
        profiles_file="$dir/profiles.yaml"
        [ -f "$profiles_file" ] || continue
        names="$(list_profile_names "$profiles_file")"
        [ -n "$names" ] || continue
        line=""
        while IFS= read -r n; do
            [ -n "$n" ] || continue
            if [ -z "$line" ]; then
                line="$n"
            else
                line="$line, $n"
            fi
        done <<EOF
$names
EOF
        printf '%s: %s\n' "$name" "$line"
        printed=1
    done < <(discover)
    [ "$printed" -eq 0 ] && echo "no build profiles declared"
    return 0
}

cmd_push() {
    local tag="latest" registry=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --tag) tag="$2"; shift 2 ;;
            --registry) registry="$2"; shift 2 ;;
            *) echo "push: unknown arg: $1" >&2; exit 1 ;;
        esac
    done
    [ -n "$registry" ] || { echo "push requires --registry" >&2; exit 1; }

    local n
    for n in $(discover); do
        docker push "$(image_for "$n" "$tag" "$registry")"
    done
}

cmd_clean() {
    local tag="latest"
    while [ $# -gt 0 ]; do
        case "$1" in
            --tag) tag="$2"; shift 2 ;;
            *) shift ;;
        esac
    done
    local n
    for n in $(discover); do
        docker rmi -f "$(image_for "$n" "$tag" "")" 2>/dev/null || true
    done
}

case "${1:-}" in
    list)  cmd_list ;;
    build) shift; cmd_build "$@" ;;
    profiles) shift; cmd_profiles "$@" ;;
    push)  shift; cmd_push "$@" ;;
    clean) shift; cmd_clean "$@" ;;
    *) echo "Usage: $0 {list|build|profiles|push|clean} [opts]" >&2; exit 1 ;;
esac
