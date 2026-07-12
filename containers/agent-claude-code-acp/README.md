# agent-claude-code-acp

English | [中文](README_zh.md)

Isolated **Claude Code** sandbox exposed over the **Agent Client Protocol (ACP)**. The container runs an ACP WebSocket server; a host-side bridge lets `acpx` drive Claude Code inside the sandbox across the Docker boundary.

## Architecture

```
acpx (host, stdio)  ──▶  ws-bridge.mjs (host)  ──WebSocket──▶  container :8080/acp
                                                                    │
                                                          spawn claude-agent-acp
                                                                    │
                                                           Claude Code (+ tools)
                                                                    │
                                                                /workspace
                                                                    ↓
                                                          LLM (DeepSeek, default)
```

- **Container** (`src/acp-server.mjs`): long-lived WebSocket server on `:8080`. Each connection spawns a `claude-agent-acp` child process and bridges NDJSON between the WS and the child's stdio. `GET /health` for liveness.
- **Host bridge** (`host/ws-bridge.mjs`): spawned by `acpx` as a stdio ACP agent; pipes stdin/stdout to the container's WS endpoint. **Not part of the image** — it runs on the host.
- Claude Code runs as non-root user `agent`, writing to `/workspace` (mounted).

## Build

Base image: `ubuntu:24.04` (multi-runtime — see [Runtimes](#runtimes)). Both `Dockerfile` (upstream) and `Dockerfile.cn` (mainland mirrors) produce the same image/tag — mirror is content-neutral, build-time only.

```bash
# from repo root
make build NAME=agent-claude-code-acp TAG=v0.1              # upstream, no runtime axis
MIRROR=cn make build NAME=agent-claude-code-acp TAG=v0.1    # mainland mirrors, same tag
make build NAME=agent-claude-code-acp TAG=v0.1-java21       # + Java 21 (Liberica)
make build NAME=agent-claude-code-acp TAG=v0.1-go1.25       # + Go 1.25
make build NAME=agent-claude-code-acp TAG=v0.1-java21-go1.25  # + both
JAVA_VERSION=17 make build NAME=agent-claude-code-acp TAG=v0.1-java21   # pin a different Java
GO_VERSION=1.25.12 make build NAME=agent-claude-code-acp TAG=v0.1-go1.25 # pin a Go patch
```

Profile tokens (`java21`, `go1.25`, …) are defined in `shared/build-profiles/axes.yaml`; this container combines them in `profiles.yaml`. See [build-profiles](../../docs/build-profiles.md).

### Multi-arch

```bash
PLATFORM=linux/amd64,linux/arm64 REGISTRY=ghcr.io/<owner> \
  make build NAME=agent-claude-code-acp TAG=v0.1   # builds + pushes via docker buildx
```

Multi-arch requires `REGISTRY` and pushes (buildx cannot load >1 platform locally). Single-arch builds load locally as usual.

## Runtimes

- **node** 22 / 24 / 26 (nvm, default **24**) · **python** 3.11–3.14 (uv, default **3.13**) · **homebrew** — always present.
- **java** (Liberica) and **go** — optional, selected by tag (`-java21`, `-go1.25`); see build-profiles.
- Switch defaults at runtime via `NODE_DEFAULT` / `PYTHON_DEFAULT` (login shells).

## Run

1. `cp config/settings.example.json config/settings.json` and fill in `ANTHROPIC_AUTH_TOKEN`.
2. `cp .env.example .env` (adjust if needed).
3. `docker compose up -d --build`.

Health: `curl http://127.0.0.1:8080/health`.

## Configuration

| Var | Default | Where | Description |
|---|---|---|---|
| `ANTHROPIC_BASE_URL` | `https://api.deepseek.com/anthropic` | env / settings.json | LLM endpoint (Anthropic-compatible) |
| `ANTHROPIC_MODEL` | `deepseek-v4-pro` | env / settings.json | Main model |
| `ANTHROPIC_SMALL_MODEL` | `deepseek-v4-flash` | env / settings.json | Small model |
| `ANTHROPIC_AUTH_TOKEN` | — | `config/settings.json` | LLM auth token (injected by entrypoint) |
| `PROJECT` | `default` | `.env` | Which `./projects/<PROJECT>` to mount at `/workspace` |
| `OPENCLAW_WORKSPACE` | `./workspace-openclaw` | `.env` | Host OpenClaw workspace, mounted at `/openclaw-workspace` |

## Connect via acpx (host side)

With the container running on `127.0.0.1:8080`, point acpx at the host bridge:

```json
{
  "defaultAgent": "sandbox-claude",
  "agents": {
    "sandbox-claude": {
      "command": "node",
      "args": ["<repo>/containers/agent-claude-code-acp/host/ws-bridge.mjs"],
      "env": { "ACP_WS_URL": "ws://127.0.0.1:8080/acp" }
    }
  }
}
```

Then `acpx sandbox-claude exec "your task"` drives Claude Code inside the container. Full session-lifecycle design in `docs/ACP-SESSION-DESIGN.md`.

## Security

- Runs as non-root user `agent`.
- `no-new-privileges:true`; CPU 2 / RAM 4G limits; `tmpfs /tmp:exec`.
- Port bound to `127.0.0.1` (no host exposure).
- **Firewall (optional, advanced):** `scripts/init-firewall.sh` restricts egress (allow ACP + LLM HTTPS only). It needs `iptables`, so the container must run as **root** with `cap_add: [NET_ADMIN]` — it is **not** auto-wired in the entrypoint (the container runs non-root by default). To enable: override `USER` to root and uncomment `cap_add` in `docker-compose.yml`, then call the script during init. See the script header.

## Notes

- `acpx` is **not** installed in the image — it's the ACP *client* and runs on the host. The image only has `claude-agent-acp` (server adapter) + the WS server.
- LLM defaults to DeepSeek (Anthropic-compatible). Point `ANTHROPIC_BASE_URL` elsewhere to use another backend.
