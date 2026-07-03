# agent-sandbox

English | [中文](README_zh.md)

A catalog of container definitions for **sandboxed execution environments** — coding-agent runtimes, code interpreters, language sandboxes, and the like. Each container is a self-contained directory with a fixed layout; the repo root holds the shared tooling and conventions that tie them together.

## Mental model

- `containers/<name>/` — one directory per container. Self-contained: its own `Dockerfile`, `.dockerignore`, `scripts/`, `tests/`, `README`. The build context is the directory itself.
- `scripts/`, `shared/`, `docs/`, `Makefile` — repo-level tooling and conventions applied across all containers.
- `CATALOG.md` — the index of every container, its purpose, image name, and status.

`tmp/` is a scratch prototype (a single coding-agent sandbox) that will be promoted into `containers/coding-agent/` later. `OpenSandbox/sandboxes/code-interpreter` (in the sibling repo) is the reference for the complex end of the spectrum.

## Quick start

```bash
make list                 # list all containers
make build                # build all (upstream mirrors, CI-friendly)
make build NAME=<name>    # build one
make build NAME=<name> CN=1   # build one behind the GFW (CN mirrors)
make lint                 # hadolint + shellcheck (graceful if tools missing)
make test                 # run each container's tests/smoke.sh
```

All `make` targets are thin wrappers over `scripts/*.sh` — call those directly if you don't have `make`.

> **Windows note:** the scripts are bash. Run them in **Git Bash** or **WSL** (or let CI do it). Plain `docker build -t agent-sandbox/<name> containers/<name>` works from PowerShell too.

## Conventions

- **Image naming:** `agent-sandbox/<name>:<tag>` (default `latest`), optional `REGISTRY` prefix → `ghcr.io/<owner>/agent-sandbox/<name>:<tag>`.
- **Mirrors:** `ARG USE_CN_MIRROR=0` (default upstream). Build with `--build-arg USE_CN_MIRROR=1` for CN apt/npm/pip mirrors. Same Dockerfile builds anywhere.
- **Layout / adding a container:** see [`docs/conventions.md`](docs/conventions.md) and [`docs/add-a-container.md`](docs/add-a-container.md).
- **Catalog:** see [`CATALOG.md`](CATALOG.md).

## Status

Scaffolding in place; no real containers landed yet. Next: promote `tmp/` → `containers/coding-agent/`.
