#!/bin/bash
# Smoke test: build (unless SKIP_BUILD=1), run detached, assert default runtime
# versions + hit /health, kill.
#   TAG=v0.1 ./tests/smoke.sh          # upstream
#   MIRROR=cn TAG=v0.1 ./tests/smoke.sh # CN variant
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="$(basename "$PWD")"
TAG="${TAG:-latest}"
IMAGE="agent-sandbox/${NAME}:${TAG}"
PORT="${PORT:-18080}"
MIRROR="${MIRROR:-}"

BUILD_ARGS=()
[ -n "${JAVA_VERSION:-}" ] && BUILD_ARGS+=( --build-arg "JAVA_VERSION=${JAVA_VERSION}" )
[ -n "${GO_VERSION:-}" ]   && BUILD_ARGS+=( --build-arg "GO_VERSION=${GO_VERSION}" )
if [ "${SKIP_BUILD:-0}" != "1" ]; then
    echo "[smoke] building $IMAGE (java=${JAVA_VERSION:-none} go=${GO_VERSION:-none})"
    DF="Dockerfile"
    [ -n "$MIRROR" ] && [ -f "Dockerfile.${MIRROR}" ] && DF="Dockerfile.${MIRROR}"
    docker build -t "$IMAGE" -f "$DF" ${BUILD_ARGS[@]+"${BUILD_ARGS[@]}"} .
fi

echo "[smoke] running $IMAGE on 127.0.0.1:${PORT}"
cid="$(docker run -d --rm -p "127.0.0.1:${PORT}:8080" "$IMAGE")"
trap 'docker kill "$cid" >/dev/null 2>&1 || true' EXIT

# default runtime versions (baked into /usr/local/bin via build-time symlinks;
# docker exec is NOT a login shell, so this proves the symlinks work).
node_ver="$(docker exec "$cid" node --version)"
python_ver="$(docker exec "$cid" python3 --version 2>&1 || true)"
brew_ver="$(docker exec "$cid" brew --version 2>&1 | head -1 || true)"
echo "[smoke] node:    ${node_ver}"
echo "[smoke] python3: ${python_ver}"
echo "[smoke] brew:    ${brew_ver}"
case "$node_ver" in
    v24.*) echo "[smoke] ok: default node 24" ;;
    *) echo "[smoke] FAIL: default node not 24 (got ${node_ver})" >&2; exit 1 ;;
esac
case "$python_ver" in
    *3.13.*) echo "[smoke] ok: default python 3.13" ;;
    *) echo "[smoke] FAIL: default python not 3.13 (got ${python_ver})" >&2; exit 1 ;;
esac
case "$brew_ver" in
    Homebrew*) echo "[smoke] ok: homebrew present" ;;
    *) echo "[smoke] FAIL: homebrew missing" >&2; exit 1 ;;
esac

# Optional axes: only checked when JAVA_VERSION / GO_VERSION are set at build.
if [ -n "${JAVA_VERSION:-}" ]; then
    jv="$(docker exec "$cid" java -version 2>&1 | head -1)"
    echo "[smoke] java: $jv"
    case "$jv" in
        *"$JAVA_VERSION"*) echo "[smoke] ok: java $JAVA_VERSION present" ;;
        *) echo "[smoke] FAIL: java $JAVA_VERSION missing (got '$jv')" >&2; exit 1 ;;
    esac
fi
if [ -n "${GO_VERSION:-}" ]; then
    gv="$(docker exec "$cid" go version 2>&1 || true)"
    echo "[smoke] go: $gv"
    case "$gv" in
        *"$GO_VERSION"*) echo "[smoke] ok: go $GO_VERSION present" ;;
        *) echo "[smoke] FAIL: go $GO_VERSION missing (got '$gv')" >&2; exit 1 ;;
    esac
fi

# Wait for /health (up to ~20s)
for _ in $(seq 1 20); do
    if curl -sf "http://127.0.0.1:${PORT}/health" >/dev/null 2>&1; then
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
