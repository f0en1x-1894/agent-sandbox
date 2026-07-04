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
