#!/bin/bash
# Lint all Dockerfiles (hadolint) and shell scripts (shellcheck).
# Missing tools are reported but non-fatal, so a local checkout without them
# still passes — CI installs both and runs this same script for shellcheck.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
rc=0

if command -v hadolint >/dev/null 2>&1; then
    echo "[lint] hadolint"
    find "$REPO_ROOT" -name 'Dockerfile*' -not -path '*/.git/*' -print0 \
        | xargs -0 -r hadolint || rc=1
else
    echo "[lint] hadolint not installed — skipping Dockerfile lint"
fi

if command -v shellcheck >/dev/null 2>&1; then
    echo "[lint] shellcheck"
    find "$REPO_ROOT" -name '*.sh' -not -path '*/.git/*' -print0 \
        | xargs -0 -r shellcheck || rc=1
else
    echo "[lint] shellcheck not installed — skipping shell lint"
fi

exit $rc
