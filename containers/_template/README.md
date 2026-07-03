# &lt;name&gt;

<!-- Replace <name> above and fill in this template. Link README_zh.md if you write one. -->
English | [中文](README_zh.md)

One-line description of what this sandbox container does.

## What's inside

- Base: `debian:12-slim` (edit `ARG BASE_IMAGE` in `Dockerfile`)
- Non-root user: `app`
- Key tools: ...

## Build

```bash
# from repo root
make build NAME=<name>           # upstream mirrors
make build NAME=<name> CN=1      # CN mirrors (behind the GFW)
```

## Run

```bash
docker compose up --build        # standalone, via docker-compose.yml
# or
docker run --rm agent-sandbox/<name>:latest
```

## Configuration

| Env var | Default | Description |
|---|---|---|
| `USE_CN_MIRROR` | `0` | Build-time only. `1` swaps to CN apt/npm/pip mirrors. |

## Security

- Runs as non-root user `app`.
- `no-new-privileges:true` in compose.
- Resource limits: 1 CPU / 1G RAM (adjust in `docker-compose.yml`).
