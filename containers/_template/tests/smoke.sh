#!/bin/bash
# Smoke test: build the image, run it, assert expected output.
# Honors SKIP_BUILD=1 (CI builds once, then runs this).
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="$(basename "$PWD")"
TAG="${TAG:-latest}"
IMAGE="agent-sandbox/${NAME}:${TAG}"

if [ "${SKIP_BUILD:-0}" != "1" ]; then
    echo "[smoke] building $IMAGE"
    docker build -t "$IMAGE" --build-arg "USE_CN_MIRROR=${USE_CN_MIRROR:-0}" .
fi

echo "[smoke] running $IMAGE"
out="$(docker run --rm "$IMAGE")"
echo "$out"

# Assert the template's CMD output. Replace this with a real assertion for your container.
case "$out" in
    *"template container ready"*)
        echo "[smoke] PASS"
        ;;
    *)
        echo "[smoke] FAIL: unexpected output" >&2
        exit 1
        ;;
esac
