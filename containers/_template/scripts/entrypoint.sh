#!/bin/bash
# entrypoint.sh — container entrypoint.
# Add init logic here (auth injection, firewall setup, etc.) before exec "$@".
set -e
exec "$@"
