#!/bin/bash
# Per-container standalone build helper.
#   ./build.sh                # build the upstream variant (Dockerfile)
#   MIRROR=cn ./build.sh      # build the CN-mirror variant (Dockerfile.cn)
# For build profiles (java/go axes) prefer `make build` from the repo root —
# see docs/build-profiles.md.
set -euo pipefail
cd "$(dirname "$0")"

NAME="$(basename "$PWD")"
TAG="${TAG:-latest}"
REGISTRY="${REGISTRY:-}"
MIRROR="${MIRROR:-}"

IMAGE="${REGISTRY:+$REGISTRY/}agent-sandbox/${NAME}:${TAG}"

DF="Dockerfile"
[ -n "$MIRROR" ] && [ -f "Dockerfile.${MIRROR}" ] && DF="Dockerfile.${MIRROR}"

echo "[build] $IMAGE (dockerfile=$DF)"
docker build -t "$IMAGE" -f "$DF" .
