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
NAME=<name> make build                  # upstream mirrors (default)
MIRROR=cn NAME=<name> make build        # mainland mirrors (same tag)
```

## Run

```bash
docker compose up --build        # standalone, via docker-compose.yml
# or
docker run --rm agent-sandbox/<name>:latest
```

## Configuration

Runtime env vars: see [`.env.example`](.env.example).

## Security

- Runs as non-root user `app`.
- `no-new-privileges:true` in compose.
- Resource limits: 1 CPU / 1G RAM (adjust in `docker-compose.yml`).
