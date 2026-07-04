#!/bin/bash
# Per-container standalone build helper. For build profiles (CN mirrors, etc.)
# prefer `NAME=agent-claude-code-acp TAG=<version>-cn make build` from the repo
# root — see docs/build-profiles.md. This helper still honors USE_CN_MIRROR directly.
set -euo pipefail
cd "$(dirname "$0")"

NAME="$(basename "$PWD")"
TAG="${TAG:-latest}"
REGISTRY="${REGISTRY:-}"
USE_CN_MIRROR="${USE_CN_MIRROR:-0}"

IMAGE="${REGISTRY:+$REGISTRY/}agent-sandbox/${NAME}:${TAG}"

echo "[build] $IMAGE (cn=$USE_CN_MIRROR)"
docker build -t "$IMAGE" --build-arg "USE_CN_MIRROR=${USE_CN_MIRROR}" .
