# Container Catalog

Every container lives under `containers/<name>/`. This file is the index — keep it in sync when you add or change a container.

| Name | Purpose | Image | Base | Status | Compose | Tests |
|---|---|---|---|---|---|---|
| `_template` | Copyable skeleton for new containers | — | `debian:12-slim` | reference | yes | yes |
| `coding-agent` | Isolated coding-agent sandbox (Claude Code via ACP) | `agent-sandbox/coding-agent` | `node:22-slim` | planned (promote `tmp/`) | yes | — |
| `python-sandbox` | Minimal Python execution sandbox | `agent-sandbox/python-sandbox` | `python:3-slim` | planned | — | — |
| `code-interpreter` | Multi-language interpreter (port from OpenSandbox) | `agent-sandbox/code-interpreter` | `ubuntu:24.04` | planned (port) | — | yes |

## Status legend

- **reference** — the `_template` dir; not built by `make build` / CI (leading underscore is skipped).
- **planned** — listed for direction; directory not created yet.
- **active** — builds and tests pass on `main`.
- **experimental** — builds, but unstable / incomplete.

## Notes

- `tmp/` at repo root is the unfinished prototype for `coding-agent`. It is **not** a catalog entry — it will be moved into `containers/coding-agent/` and deleted once promoted.
