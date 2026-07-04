# AGENTS.md

## What this repo is
- `agent-sandbox` is a catalog of **self-contained sandbox container definitions** under `containers/<name>/`; the repo root only provides shared tooling, docs, and the index in `CATALOG.md`.
- Today the only active implementation is `containers/agent-claude-code-acp/`; `_template` is the copyable reference and is intentionally skipped by root build/test/CI flows.

## Big-picture architecture
- Treat each container directory as the unit of development: its own `Dockerfile`, `.dockerignore`, `scripts/`, `src/`, `tests/`, `README.md`.
- Build context is **the container directory itself**, not the repo root. `shared/` contains reference snippets only; you cannot `COPY` from it during image build.
- The concrete example is `agent-claude-code-acp`:
  - container-side server: `src/acp-server.mjs`
  - host-side stdio↔WS bridge: `host/ws-bridge.mjs` (**runs on the host, not in the image**)
  - runtime mounts and limits: `docker-compose.yml`
  - token injection before launch: `scripts/entrypoint.sh`
- Data flow for that container is: `acpx` (host stdio client) → `host/ws-bridge.mjs` → `ws://127.0.0.1:8080/acp` → `src/acp-server.mjs` → spawned `claude-agent-acp` child → Claude Code operating in mounted `/workspace`.
- `src/acp-server.mjs` is a long-lived WebSocket server with `GET /health`; each connection spawns a fresh `claude-agent-acp` process and bridges raw NDJSON over stdio.

## Repository workflows that matter
- Main entrypoints are `make build`, `make lint`, `make test`; they are thin wrappers over `scripts/build.sh`, `scripts/lint.sh`, `scripts/test.sh`.
- Build a single container; build variants are selected by the image tag (see docs/build-profiles.md):
  - `NAME=agent-claude-code-acp make build`                # default (upstream)
  - `NAME=agent-claude-code-acp TAG=v0.1-cn make build`    # CN mirrors
  - `make profiles`                                        # list declared profiles
- Tests are **opt-in per container**: an executable `tests/smoke.sh` makes `make test` and CI pick that container up automatically.
- CI behavior mirrors local structure: `.github/workflows/ci.yml` discovers every `containers/*/Dockerfile` except underscore-prefixed dirs, runs hadolint on that container Dockerfile, builds `agent-sandbox/<name>:ci`, then reruns `tests/smoke.sh` with `TAG=ci SKIP_BUILD=1`.
- `scripts/lint.sh` is intentionally forgiving locally: if `hadolint` or `shellcheck` are missing it prints a skip message and still exits 0.
- On this macOS checkout, `make list` / `scripts/build.sh list` prints containers but exits `1`; do not use it as a success gate without fixing `cmd_list()` first.

## Project-specific conventions
- Container naming is semantic: `<family>-<runtime>[-<protocol>]`, e.g. `agent-claude-code-acp`. `agent-*` containers must carry an access suffix (`acp`, `cli`, `http`); `exec-*` containers omit it.
- Keep shell/bootstrap logic in `scripts/` and actual runtime code in `src/`; `docs/conventions.md` explicitly says not to copy the old `tmp/` habit of dumping everything at the container root.
- `.dockerignore` files use an **allowlist** pattern (`**` then `!path` for every copied file). See `containers/_template/.dockerignore` and `containers/agent-claude-code-acp/.dockerignore`.
- Dockerfiles that install packages preserve `ARG USE_CN_MIRROR=0` (and `ARG MIRROR_SOURCE=`); build variants now come from the tag/profile system (docs/build-profiles.md), not a `CN=` flag.
- Prefer the non-root user pattern unless there is a concrete reason not to; `agent-claude-code-acp` runs as `agent`, and `_template` shows the minimal version with `app`.
- If you add or materially change a container, update `CATALOG.md`; that file is the repo-wide inventory and status board.
- Docs are English-primary, with optional Chinese mirrors (`README_zh.md`, `docs/zh/*`) that may lag behind the English source.

## `agent-claude-code-acp` specifics to preserve
- `docker-compose.yml` binds `127.0.0.1:8080:8080`, mounts `./projects/${PROJECT:-default}` to `/workspace`, mounts `config/settings.json` read-only into `/home/agent/.claude/settings.json`, and persists sessions in `sandbox-claude-data`.
- `scripts/entrypoint.sh` injects `ANTHROPIC_AUTH_TOKEN` from `settings.json` only when the env var is absent; preserve that precedence if you change startup.
- `host/ws-bridge.mjs` must remain host-runnable; it is deliberately excluded from the image and only mentioned in `.dockerignore` comments/README.
- The optional firewall (`scripts/init-firewall.sh`) is **not auto-enabled**: it requires root + `NET_ADMIN`, while the default container runs non-root. Keep docs and compose comments aligned with that security boundary.

## Safe ways to extend this repo
- Start from `containers/_template/`, then adjust `Dockerfile`, `.dockerignore`, `scripts/`, `src/`, `tests/smoke.sh`, `README.md`, and `CATALOG.md` together.
- When adding files used by `Dockerfile COPY`, remember the matching `!path` entry in that container’s `.dockerignore`; missing allowlist lines are a common source of broken builds here.
- When documenting run instructions, prefer the per-container `README.md` plus repo-level `docs/add-a-container.md`, `docs/conventions.md`, and `docs/agent-access.md` over inventing new patterns.
