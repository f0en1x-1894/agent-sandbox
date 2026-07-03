#!/bin/bash
# Repo-level build orchestrator for container definitions.
#
# Usage:
#   scripts/build.sh list
#   scripts/build.sh build [--name NAME] [--tag TAG] [--registry REG] [--cn 0|1]
#   scripts/build.sh push  --registry REG [--tag TAG]
#   scripts/build.sh clean [--tag TAG]
#
# Image naming: ${REGISTRY:+$REGISTRY/}agent-sandbox/${NAME}:${TAG}
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONTAINERS_DIR="$REPO_ROOT/containers"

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
}

cmd_build() {
    local name="" tag="latest" registry="" cn="0"
    while [ $# -gt 0 ]; do
        case "$1" in
            --name) name="$2"; shift 2 ;;
            --tag) tag="$2"; shift 2 ;;
            --registry) registry="$2"; shift 2 ;;
            --cn) cn="$2"; shift 2 ;;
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

    local n dir img
    for n in $names; do
        dir="$CONTAINERS_DIR/$n"
        [ -f "$dir/Dockerfile" ] || { echo "skip: $n (no Dockerfile at $dir)" >&2; continue; }
        img="$(image_for "$n" "$tag" "$registry")"
        echo "[build] $img  (cn=$cn)  context=$dir"
        docker build -t "$img" --build-arg "USE_CN_MIRROR=$cn" "$dir"
    done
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
    push)  shift; cmd_push "$@" ;;
    clean) shift; cmd_clean "$@" ;;
    *) echo "Usage: $0 {list|build|push|clean} [opts]" >&2; exit 1 ;;
esac
