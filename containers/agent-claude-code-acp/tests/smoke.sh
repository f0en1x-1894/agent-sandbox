#!/bin/bash
# Smoke test: build, run detached, hit /health, assert, kill.
# Honors SKIP_BUILD=1 (CI builds once, then runs this).
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="$(basename "$PWD")"
TAG="${TAG:-latest}"
IMAGE="agent-sandbox/${NAME}:${TAG}"
PORT="${PORT:-18080}"

if [ "${SKIP_BUILD:-0}" != "1" ]; then
    echo "[smoke] building $IMAGE"
    docker build -t "$IMAGE" --build-arg "USE_CN_MIRROR=${USE_CN_MIRROR:-0}" .
fi

echo "[smoke] running $IMAGE on 127.0.0.1:${PORT}"
cid="$(docker run -d --rm -p "127.0.0.1:${PORT}:8080" "$IMAGE")"
trap 'docker kill "$cid" >/dev/null 2>&1 || true' EXIT

# Wait for /health (up to ~20s)
out=""
for _ in $(seq 1 20); do
    if out="$(curl -sf "http://127.0.0.1:${PORT}/health" 2>/dev/null)"; then
        break
    fi
    sleep 1
done

out="$(curl -sf "http://127.0.0.1:${PORT}/health")"
echo "$out"
case "$out" in
    *'"status":"ok"'*|*'"status": "ok"'*) echo "[smoke] PASS" ;;
    *) echo "[smoke] FAIL: /health unexpected output" >&2; exit 1 ;;
esac
