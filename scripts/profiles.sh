# shellcheck shell=bash
#
# scripts/profiles.sh
#
# Pure-ish build-profile resolver helpers. Sourced by scripts/build.sh and by
# scripts/test-profiles.sh. yq is invoked ONLY by expand_profile/require_yq
# (added in Task 2); the helpers below are yq-free so default-profile builds
# never require yq.
#
# Bash 3.2-compatible (no associative arrays).

# profile_match <tag> <profile1> [profile2 ...]
# Print the longest profile name P such that tag ends with "-P" and the version
# prefix is non-empty. Print nothing if no profile matches (default profile).
profile_match() {
    local tag="$1"; shift
    local best="" p suffix prefix_len
    for p in "$@"; do
        [ -n "$p" ] || continue
        suffix="-$p"
        case "$tag" in
            *"$suffix")
                prefix_len=$(( ${#tag} - ${#suffix} ))
                if [ "$prefix_len" -gt 0 ] && [ ${#p} -gt ${#best} ]; then
                    best="$p"
                fi
                ;;
        esac
    done
    printf '%s' "$best"
}

# list_profile_names <profiles.yaml>
# Print the top-level keys under `profiles:`, one per line. Portable awk
# (BSD + GNU); does not invoke yq.
list_profile_names() {
    awk '
        /^profiles:[[:space:]]*$/ { inprof = 1; next }
        inprof && /^[^[:space:]#]/ { inprof = 0 }
        inprof {
            line = $0
            sub(/^[[:space:]]+/, "", line)
            if (match(line, /^[A-Za-z0-9_.-]+:/)) {
                print substr(line, 1, RLENGTH - 1)
            }
        }
    ' "$1"
}

# apply_env_overrides
# Read "K=V" lines on stdin. For each, if environment variable K is set, emit
# "K=<env value>"; otherwise emit the line unchanged. Build-arg keys must be
# valid shell identifiers for the indirect expansion to work.
apply_env_overrides() {
    local k v
    while IFS='=' read -r k v; do
        [ -n "$k" ] || continue
        if [ -n "${!k+x}" ]; then
            printf '%s=%s\n' "$k" "${!k}"
        else
            printf '%s=%s\n' "$k" "$v"
        fi
    done
}

# dedup_keep_last
# Read "K=V" lines on stdin; emit one line per distinct key, keeping the LAST
# value seen for each (last-axis-wins), in first-seen key order. Portable awk.
dedup_keep_last() {
    awk -F'=' '
        NF == 0 { next }
        {
            key = $1
            sub(/^[^=]*=/, "", $0)
            last[key] = $0
            if (!(key in seen)) { seen[key] = 1; order[++n] = key }
        }
        END {
            for (i = 1; i <= n; i++) print order[i] "=" last[order[i]]
        }
    '
}

# require_yq
# Return 0 if yq is present and behaves like mikefarah/yq (Go); else print a
# clear error and return 1.
require_yq() {
    if ! command -v yq >/dev/null 2>&1; then
        echo "error: 'yq' is required to resolve a build profile (tag matched a profile)." >&2
        echo "       install mikefarah/yq: https://github.com/mikefarah/yq" >&2
        return 1
    fi
    if ! printf 'a: 1\n' | yq '.a' - >/dev/null 2>&1; then
        echo "error: 'yq' found but it does not behave like mikefarah/yq (Go)." >&2
        return 1
    fi
    return 0
}

# expand_profile <profile> <profiles.yaml> <axes.yaml>
# Print merged "K=V" build-args for the profile. Requires yq.
expand_profile() {
    local profile="$1" profiles_file="$2" axes_file="$3"
    local pairs axis token fragment all=""
    pairs=$(yq ".profiles.\"$profile\" | to_entries | .[] | .key + \"=\" + (.value | tostring)" \
            "$profiles_file") || return 1
    while IFS='=' read -r axis token; do
        [ -n "$axis" ] || continue
        fragment=$(yq ".\"$axis\".\"$token\" | to_entries | .[] | .key + \"=\" + (.value | tostring)" \
                   "$axes_file") || return 1
        [ -n "$fragment" ] && all+="$fragment"$'\n'
    done <<EOF
$pairs
EOF
    printf '%s' "$all" | dedup_keep_last
}

# resolve_build_args <tag> <container_dir> <axes.yaml>
# Print final "K=V" build-args (env overrides applied). Empty output = default
# profile (no args). yq is touched only when a profile actually matches.
resolve_build_args() {
    local tag="$1" container_dir="$2" axes_file="$3"
    local profiles_file="$container_dir/profiles.yaml"
    [ -f "$profiles_file" ] || return 0

    local names
    names="$(list_profile_names "$profiles_file")"
    [ -n "$names" ] || return 0

    local matched
    # shellcheck disable=SC2086  # intentional word-splitting of profile names
    matched="$(profile_match "$tag" $names)"
    [ -n "$matched" ] || return 0

    require_yq || return 1

    local args
    args="$(expand_profile "$matched" "$profiles_file" "$axes_file")" || return 1
    printf '%s\n' "$args" | apply_env_overrides
}

# select_dockerfile <container_dir> <mirror>
# Print the Dockerfile path to build. When <mirror> is non-empty AND
# <container_dir>/Dockerfile.<mirror> exists, use the mirror variant; otherwise
# the default <container_dir>/Dockerfile. Lets a container ship a self-contained
# Dockerfile.<mirror> (e.g. Dockerfile.cn) selected by the MIRROR env at build
# time. Mirror is content-neutral — both produce the same tag.
select_dockerfile() {
    local dir="$1" mirror="${2:-}"
    local candidate
    if [ -n "$mirror" ]; then
        candidate="$dir/Dockerfile.$mirror"
        if [ -f "$candidate" ]; then
            printf '%s' "$candidate"
            return 0
        fi
    fi
    printf '%s' "$dir/Dockerfile"
}
