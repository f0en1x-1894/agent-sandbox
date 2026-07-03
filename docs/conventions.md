# Conventions

The contract every container in this repo follows. Keep it small and real — if a rule isn't earning its keep, delete it.

## Per-container layout

```
containers/<name>/
├── Dockerfile              # required. split into Dockerfile + Dockerfile.base when a heavy base is worth caching
├── .dockerignore           # required. allowlist style (see below)
├── docker-compose.yml      # optional. only if the container can run standalone locally
├── .env.example            # optional. runtime knobs, copied to .env
├── README.md               # required. README_zh.md too if you write Chinese
├── build.sh                # optional. per-container build helper (most use `make build NAME=<name>` instead)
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

Don't dump everything at the directory root (the `tmp/` prototype does this — don't copy that habit).

## Image naming

```
${REGISTRY:+$REGISTRY/}agent-sandbox/${NAME}:${TAG}
```

- `NAME` — the directory name under `containers/`.
- `TAG` — default `latest`. Use semver (`v0.1`, `v0.1.2`) for releases.
- `REGISTRY` — optional. Empty for local builds; `ghcr.io/<owner>` for GitHub Container Registry, or your Aliyun ACR.

Examples:
- local: `agent-sandbox/coding-agent:latest`
- GHCR: `ghcr.io/f0en1x-1894/agent-sandbox/coding-agent:v0.1`

## Mirrors (`ARG USE_CN_MIRROR`)

Every Dockerfile that installs packages should accept:

```dockerfile
ARG USE_CN_MIRROR=0
```

Default `0` = upstream (builds anywhere, CI-friendly). `1` swaps apt → Aliyun, npm/pip → Tencent. This keeps one Dockerfile working both behind the GFW and globally. See `shared/dockerfile-snippets/cn-mirror.Dockerfile` for the ready pattern.

Build with: `make build NAME=<name> CN=1`.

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
