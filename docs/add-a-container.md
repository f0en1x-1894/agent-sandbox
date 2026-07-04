# Add a container

English | [中文](zh/add-a-container.md)

5-minute recipe to add a new sandbox container, following [`conventions.md`](conventions.md).

## 1. Copy the template

```bash
cp -r containers/_template containers/<your-name>
cd containers/<your-name>
```

Pick the name as `<family>-<runtime>[-<protocol>]` (see [`conventions.md`](conventions.md)):

- `family` — `agent` (LLM coding agent) or `exec` (code runtime, no agency).
- `runtime` — the agent or runtime (`claude-code`, `codex`, `opencode`, `python`, …).
- `protocol` — `acp` / `cli` / `http`. **Required for `agent` containers; omitted for `exec`.** Check [`agent-access.md`](agent-access.md) for which protocol your agent supports natively.

The name becomes the image name (`agent-sandbox/<your-name>`). Examples: `agent-claude-code-acp`, `agent-codex-cli`, `exec-python`.

## 2. Edit the Dockerfile

Open `Dockerfile`. At minimum:

- Change `ARG BASE_IMAGE=debian:12-slim` to whatever base you need.
- Add your `RUN apt-get install ...`, `COPY`, `ENV`, etc.
- Keep `ARG USE_CN_MIRROR=0` (and `ARG MIRROR_SOURCE=`) and the non-root user pattern unless you have a reason not to. To publish build variants, add a `profiles.yaml` — see [`build-profiles.md`](build-profiles.md).

If the base is heavy and slow to rebuild, split it: put the slow toolchain in `Dockerfile.base`, build it once (`docker build -f Dockerfile.base -t agent-sandbox/<name>-base .`), and `FROM agent-sandbox/<name>-base` in `Dockerfile`. See `OpenSandbox/sandboxes/code-interpreter` for the pattern.

## 3. Update `.dockerignore`

Add a `!<path>` line for **every** file or directory your `Dockerfile` `COPY`s. The template only allows `Dockerfile` and `scripts/entrypoint.sh`.

## 4. Fill in the rest (as needed)

- `docker-compose.yml` — rename the service, set `image: agent-sandbox/<name>:latest`, add ports/volumes/healthcheck.
- `.env.example` — list runtime env vars.
- `scripts/entrypoint.sh` — add init logic (auth injection, firewall, etc.) before `exec "$@"`. The shape depends on the protocol: `-cli` runs a one-shot command and exits; `-acp` / `-http` run a long-lived server (see [`agent-access.md`](agent-access.md)).
- `src/` — put app code here, `COPY` it in.
- `tests/smoke.sh` — already a working smoke test; adjust the expected output to match your `CMD`.
- `README.md` (+ `README_zh.md`) — describe the container.

## 5. Register in the catalog

Add a row to [`../CATALOG.md`](../CATALOG.md):

```
| <your-name> | <one-line purpose> | agent-sandbox/<name> | <base> | active | yes | yes |
```

## 6. Build, lint, test

```bash
NAME=<your-name> make build                  # upstream mirrors (default)
NAME=<your-name> TAG=v0.1-cn make build      # if you're behind the GFW
make lint
make test
```

All three should pass before you commit.

## 7. Commit

```bash
git add containers/<your-name> CATALOG.md
git commit -m "add <your-name> container"
```

CI will build, lint, and test it automatically on push.
