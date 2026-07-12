# Container Catalog

Every container lives under `containers/<name>/`. This file is the index — keep it in sync when you add or change a container.

| Name | Purpose | Image | Base | Status | Compose | Tests |
|---|---|---|---|---|---|---|
| `_template` | Copyable skeleton for new containers (Dockerfile + Dockerfile.cn mirror variant) | — | `debian:12-slim` | reference | yes | yes |
| `agent-claude-code-acp` | Multi-runtime Claude Code sandbox over ACP (node/python/brew + optional java/go) | `agent-sandbox/agent-claude-code-acp` | `ubuntu:24.04` | active | yes | yes |
| `python-sandbox` | Minimal Python execution sandbox | `agent-sandbox/python-sandbox` | `python:3-slim` | planned | — | — |
| `code-interpreter` | Multi-language interpreter (port from OpenSandbox) | `agent-sandbox/code-interpreter` | `ubuntu:24.04` | planned (port) | — | yes |

## Status legend

- **reference** — the `_template` dir; not built by `make build` / CI (leading underscore is skipped).
- **planned** — listed for direction; directory not created yet.
- **active** — builds and tests pass on `main`.
- **experimental** — builds, but unstable / incomplete.
