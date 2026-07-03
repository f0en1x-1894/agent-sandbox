#!/bin/bash
# entrypoint.sh — inject ANTHROPIC_AUTH_TOKEN from settings.json
set -e

SETTINGS="/home/agent/.claude/settings.json"

if [ -f "$SETTINGS" ] && [ -z "${ANTHROPIC_AUTH_TOKEN:-}" ]; then
    TOKEN=$(node -p "try{require('$SETTINGS').env.ANTHROPIC_AUTH_TOKEN||''}catch(e){''}" 2>/dev/null)
    if [ -n "$TOKEN" ] && [ "$TOKEN" != "undefined" ]; then
        export ANTHROPIC_AUTH_TOKEN="$TOKEN"
        echo "[entrypoint] ANTHROPIC_AUTH_TOKEN injected from settings.json"
    fi
fi

exec "$@"
