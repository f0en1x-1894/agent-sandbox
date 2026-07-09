# shellcheck shell=bash
# /etc/profile.d/sandbox-runtimes.sh — applied in login shells only.
#
# Defaults (node 24, python 3.13) are ALREADY on PATH via build-time symlinks in
# /usr/local/bin, so every process finds them. This script switches to a
# *different* version when NODE_DEFAULT / PYTHON_DEFAULT ask for one, and sets up
# Homebrew's shellenv.

_nvm="${NVM_DIR:-/home/agent/.nvm}/nvm.sh"
if [ -n "${NODE_DEFAULT:-}" ] && [ -s "$_nvm" ]; then
    # shellcheck disable=SC1090,SC1091
    . "$_nvm"
    nvm use "$NODE_DEFAULT" >/dev/null 2>&1 || true
fi
unset _nvm

if [ -n "${PYTHON_DEFAULT:-}" ] && command -v uv >/dev/null 2>&1; then
    _py="$(uv python find "${PYTHON_DEFAULT}" 2>/dev/null || true)"
    if [ -n "$_py" ] && [ -x "$_py" ]; then
        _pybin="$(dirname "$_py")"
        case ":${PATH}:" in
            *":${_pybin}:"*) ;;
            *) export PATH="${_pybin}:${PATH}" ;;
        esac
    fi
    unset _py _pybin
fi

if [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv 2>/dev/null)"
fi
