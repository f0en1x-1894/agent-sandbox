#!/bin/bash
# Per-container standalone build helper. For build profiles prefer
# `NAME=<name> TAG=<version>-<profile> make build` from the repo root —
# see ../../docs/build-profiles.md. This helper honors MIRROR directly:
# MIRROR=cn selects Dockerfile.cn when present (mirrors select_dockerfile).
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
