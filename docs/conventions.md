# Conventions

English | [中文](zh/conventions.md)

The contract every container in this repo follows. Keep it small and real — if a rule isn't earning its keep, delete it.

## Documentation language

Docs are **English-primary**; Chinese mirrors live in `zh/<doc>.md` (same filename, language carried by the directory) and may lag the English source. Link the two at the top of each file (`English | [中文](zh/<doc>.md)` and `[English](../<doc>.md)`). Container `README.md` / `README_zh.md` keeps the suffix style — GitHub/tooling needs `README.md` at the dir root.

## Per-container layout

```
containers/<name>/
├── Dockerfile              # required. optional Dockerfile.<mirror> variants (e.g. Dockerfile.cn); split a heavy base into Dockerfile.base only when caching is worth it
├── .dockerignore           # required. allowlist style (see below)
├── docker-compose.yml      # optional. only if the container can run standalone locally
├── .env.example            # optional. runtime knobs, copied to .env
├── README.md               # required. README_zh.md too if you write Chinese
├── build.sh                # optional. per-container build helper (most use `NAME=<name> make build` instead)
├── profiles.yaml           # optional. declares this container's build profiles (see build-profiles.md)
├── scripts/                # shell helpers: entrypoint.sh, init-*.sh, version-switch, etc.
├── src/                    # app code that gets COPYed into the image and run (e.g. a server .mjs)
├── tests/                  # tests/smoke.sh opts the container into `make test` / CI
├── config/                 # default config files (baked in or mounted)
└── docs/                   # design notes for this container
```

Required vs optional is the only distinction that matters. A minimal container is just `Dockerfile` + `.dockerignore` + `README.md`.

### `scripts/` vs `src/`

- `scripts/` — shell helpers (entrypoint, init, env setup). Run during container start or build.
- `src/` — actual application code the image executes (a server, a bridge). Gets `COPY`d in.

Don't dump everything at the directory root — keep shell/bootstrap logic in `scripts/` and actual runtime code in `src/`.

## Naming

Directory and image name follow `<family>-<runtime>[-<protocol>]`:

- `family` — `agent` (LLM-driven coding agent) or `exec` (code execution runtime, no agency).
- `runtime` — what runs (`claude-code`, `codex`, `opencode`, `python`, `code-interpreter`…). May itself contain hyphens.
- `protocol` — the **access method** suffix. **agent containers always carry one**; **exec containers omit it** (their runtime implies the protocol). Values: `acp` / `cli` / `http`.

The three access methods — ACP protocol, CLI command, HTTP interface — are defined in [`agent-access.md`](agent-access.md), along with which agent natively supports which. MCP and WebSocket are **not** access-method suffixes (see that doc's background).

Examples: `agent-claude-code-acp`, `agent-codex-cli`, `agent-opencode-http`, `exec-python`, `exec-code-interpreter`.

The image name mirrors the directory:

```
${REGISTRY:+$REGISTRY/}agent-sandbox/${NAME}:${TAG}
```

- `NAME` — the directory name under `containers/` (the full `<family>-<runtime>[-<protocol>]`).
- `TAG` — default `latest`. Use semver (`v0.1`, `v0.1.2`) for releases.
- `REGISTRY` — optional. Empty for local builds; `ghcr.io/<owner>` for GitHub Container Registry, or your Aliyun ACR.

Examples:
- local: `agent-sandbox/agent-claude-code-acp:latest`
- GHCR: `ghcr.io/f0en1x-1894/agent-sandbox/agent-opencode-http:v0.1`

## Mirrors (`MIRROR` env → `Dockerfile.<mirror>`)

A container that needs a mainland-mirror build ships a self-contained
`Dockerfile.<mirror>` (e.g. `Dockerfile.cn`) alongside `Dockerfile`. Build with:

    MIRROR=cn make build NAME=<name>

`select_dockerfile` picks `Dockerfile.cn` when it exists, else `Dockerfile`. The
mirror is **build-time only** — the resulting image is functionally identical to
the upstream build and uses the **same tag**. Use this when the CN variant needs
different fetchers/URLs than ARG swaps can express (see `agent-claude-code-acp`).
Mirror source URLs (aliyun/ghproxy/npmmirror/tuna) are design choices; declare
them directly in `Dockerfile.<mirror>`, not via a build-arg.

Runtime variants (java/go) are unrelated to mirrors — they come from build
profiles (see [build-profiles.md](build-profiles.md)).

## Build profiles (`profiles.yaml`)

The image **tag** selects an **optional runtime variant** (`<version>-<profile>`). Tokens (`java21`, `go1.25`, …) are defined once in `shared/build-profiles/axes.yaml` and combined per container in `containers/<name>/profiles.yaml`. Mirrors are **not** a profile — they are a separate build-time concern (`MIRROR` env); see [Mirrors](#mirrors-mirror-env--dockerfilemirror) above. Example:

```yaml
# containers/<name>/profiles.yaml
profiles:
  java21: { java: java21 }
```

Build: `NAME=<name> TAG=v0.1-java21 make build`. List them: `make profiles`. Full mechanism (tag grammar, yq requirement, env overrides): [`build-profiles.md`](build-profiles.md).

## Build context & `.dockerignore`

The build context is **the container directory itself** (`containers/<name>/`), not the repo root. This keeps contexts small and containers self-contained.

`.dockerignore` uses the **allowlist** style — ignore everything, re-include only what the image needs:

```
**
!Dockerfile
!scripts/entrypoint.sh
!src/server.mjs
```

Add one line per file/dir your `Dockerfile` `COPY`s. This is the `OpenSandbox/sandboxes/code-interpreter` pattern; it prevents accidental secrets/context bloat.

## README

Every container has a `README.md`. If you write Chinese (this repo's author does), add `README_zh.md` and link the two at the top. Cover: what the container is, how to build, how to run, env vars, and any security notes (firewall, non-root user, resource limits).

## Tests

A container opts into testing by providing an executable `tests/smoke.sh`. The script should build the image and assert something basic (runs, prints expected output, health endpoint responds). `make test` and CI pick it up automatically.

Use `SKIP_BUILD=1` env to skip the rebuild step when the image was already built (CI uses this).

## CATALOG.md

Add a row to `CATALOG.md` when you create a container, and update its `Status` column as it matures. This is the single index — don't let it drift.

## The `_template` directory

`containers/_template/` is a copyable skeleton demonstrating every convention above. Leading underscore = skipped by `make build` / `make test` / CI. See [`add-a-container.md`](add-a-container.md).
