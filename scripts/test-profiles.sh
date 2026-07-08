#!/bin/bash
# Tests for scripts/profiles.sh (sourced). Pure-helper tests need no yq;
# the expand/resolve block is gated on yq being installed.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
. "$ROOT/scripts/profiles.sh"

FIX_DIR="$ROOT/tests/fixtures/build-profiles"
FIX_PROF="$FIX_DIR/profiles.yaml"
# Reserved for the yq-gated expand/resolve tests added in Task 2.
# shellcheck disable=SC2034
FIX_AXES="$FIX_DIR/axes.yaml"

PASS=0
FAIL=0

assert_eq() {  # <desc> <actual> <expected>
    if [ "$2" = "$3" ]; then echo "  ok: $1"; PASS=$((PASS + 1));
    else echo "  FAIL: $1 -- got '$2' want '$3'"; FAIL=$((FAIL + 1)); fi
}
assert_empty() {  # <desc> <actual>
    if [ -z "$2" ]; then echo "  ok: $1"; PASS=$((PASS + 1));
    else echo "  FAIL: $1 -- got '$2' want empty"; FAIL=$((FAIL + 1)); fi
}
assert_contains() {  # <desc> <haystack> <needle>
    if printf '%s' "$2" | grep -qF -- "$3"; then echo "  ok: $1"; PASS=$((PASS + 1));
    else echo "  FAIL: $1 -- '$3' not in '$2'"; FAIL=$((FAIL + 1)); fi
}
refuses() {  # <desc> <haystack> <needle>
    if printf '%s' "$2" | grep -qF -- "$3"; then echo "  FAIL: $1 -- '$3' should be absent"; FAIL=$((FAIL + 1));
    else echo "  ok: $1"; PASS=$((PASS + 1)); fi
}

echo "== profile_match =="
assert_eq "longest match wins" \
    "$(profile_match v0.1-java11-cn java11-cn java8-cn-alibaba cn)" "java11-cn"
assert_eq "only cn declared matches cn suffix" \
    "$(profile_match v0.1-java11-cn cn)" "cn"
assert_eq "plain cn tag with cn declared" \
    "$(profile_match v0.1-cn cn java11-cn)" "cn"
assert_empty "bare profile name, no version" "$(profile_match cn cn)"
assert_empty "no dash in tag" "$(profile_match latest cn)"
assert_empty "no match" "$(profile_match v0.1 java11-cn)"

echo "== list_profile_names =="
expected=$(printf 'cn\njava11-cn\njava8-cn-alibaba\nupstream\n' | sort)
actual=$(list_profile_names "$FIX_PROF" | sort)
assert_eq "profile name set (order-independent)" "$actual" "$expected"

echo "== apply_env_overrides =="
export JAVA_VERSION=17
out=$(printf 'USE_CN_MIRROR=1\nJAVA_VERSION=11\n' | apply_env_overrides)
assert_contains "override applied" "$out" "JAVA_VERSION=17"
assert_contains "untouched key kept" "$out" "USE_CN_MIRROR=1"
refuses "stale value gone" "$out" "JAVA_VERSION=11"
unset JAVA_VERSION

echo "== expand_profile / resolve_build_args (needs mikefarah/yq) =="
if ! command -v yq >/dev/null 2>&1; then
    echo "  skip: yq not installed (install mikefarah/yq to run these)"
else
    out=$(expand_profile java8-cn-alibaba "$FIX_PROF" "$FIX_AXES")
    assert_contains "expands JAVA_VERSION=8"  "$out" "JAVA_VERSION=8"
    assert_contains "expands USE_CN_MIRROR=1" "$out" "USE_CN_MIRROR=1"
    assert_contains "expands MIRROR_SOURCE=aliyun" "$out" "MIRROR_SOURCE=aliyun"

    # Regression: multi-fragment profile must emit each K=V on its own line,
    # not glued together. The previous `all+="$fragment"` (no trailing
    # newline) produced `JAVA_VERSION=8USE_CN_MIRROR=1`, which assert_contains
    # cannot catch (the glued line still *contains* `JAVA_VERSION=8`). Use an
    # exact-match assertion comparing the full resolved output.
    r=$(resolve_build_args v0.1-java8-cn-alibaba "$FIX_DIR" "$FIX_AXES")
    expected_multi=$(printf 'JAVA_VERSION=8\nUSE_CN_MIRROR=1\nMIRROR_SOURCE=aliyun')
    assert_eq "multi-fragment profile yields one line per axis (no glue)" \
        "$r" "$expected_multi"

    out=$(expand_profile upstream "$FIX_PROF" "$FIX_AXES")
    assert_empty "empty-profile fragment => no args" "$out"

    r=$(resolve_build_args v0.1-java8-cn-alibaba "$FIX_DIR" "$FIX_AXES")
    assert_contains "resolve composes fragment" "$r" "MIRROR_SOURCE=aliyun"

    r=$(resolve_build_args v0.1-upstream "$FIX_DIR" "$FIX_AXES")
    assert_empty "resolve default profile => no args" "$r"

    r=$(resolve_build_args v0.1-nope "$FIX_DIR" "$FIX_AXES")
    assert_empty "unmatched tag => default (no args)" "$r"

    export JAVA_VERSION=99
    r=$(resolve_build_args v0.1-java11-cn "$FIX_DIR" "$FIX_AXES")
    assert_contains "env override wins over profile" "$r" "JAVA_VERSION=99"
    refuses "profile value not used when env set" "$r" "JAVA_VERSION=11"
    unset JAVA_VERSION
fi

echo "== select_dockerfile =="
TD="$(mktemp -d)"
: > "$TD/Dockerfile"
: > "$TD/Dockerfile.cn"
assert_eq "mirror=cn selects Dockerfile.cn when present" \
    "$(select_dockerfile "$TD" cn)" "$TD/Dockerfile.cn"
assert_eq "no mirror arg selects Dockerfile" \
    "$(select_dockerfile "$TD" "")" "$TD/Dockerfile"
assert_eq "unset mirror arg selects Dockerfile" \
    "$(select_dockerfile "$TD")" "$TD/Dockerfile"
assert_eq "unknown mirror falls back to Dockerfile" \
    "$(select_dockerfile "$TD" zz)" "$TD/Dockerfile"
# variant absent → default even when mirror requested
TD2="$(mktemp -d)"; : > "$TD2/Dockerfile"
assert_eq "mirror requested but no variant → default" \
    "$(select_dockerfile "$TD2" cn)" "$TD2/Dockerfile"
rm -rf "$TD" "$TD2"

echo
echo "results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
