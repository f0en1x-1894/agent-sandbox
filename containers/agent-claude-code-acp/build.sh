#!/bin/bash
# Per-container build helper. Most of the time use
# `make build NAME=agent-claude-code-acp` from the repo root instead.
set -euo pipefail
cd "$(dirname "$0")"

NAME="$(basename "$PWD")"
TAG="${TAG:-latest}"
REGISTRY="${REGISTRY:-}"
USE_CN_MIRROR="${USE_CN_MIRROR:-0}"

IMAGE="${REGISTRY:+$REGISTRY/}agent-sandbox/${NAME}:${TAG}"

echo "[build] $IMAGE (cn=$USE_CN_MIRROR)"
docker build -t "$IMAGE" --build-arg "USE_CN_MIRROR=${USE_CN_MIRROR}" .
