#!/bin/bash
# Run each container's tests/smoke.sh if present.
# A container opts into testing by providing an executable tests/smoke.sh.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TAG="${TAG:-latest}"
rc=0
n=0

for d in "$REPO_ROOT"/containers/*/; do
    [ -d "$d" ] || continue
    name="$(basename "$d")"
    [ "$name" = "_template" ] && continue
    if [ -x "$d/tests/smoke.sh" ]; then
        echo "[test] $name"
        ( cd "$d" && TAG="$TAG" bash tests/smoke.sh ) || { echo "[test] FAIL $name"; rc=1; }
        n=$((n + 1))
    fi
done

if [ "$n" -eq 0 ]; then
    echo "[test] no containers have tests/smoke.sh"
fi
exit $rc
