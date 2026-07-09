# agent-claude-code-acp

[English](README.md) | 中文

隔离的 **Claude Code** 沙箱，通过 **Agent Client Protocol (ACP)** 暴露。容器跑一个 ACP WebSocket server；宿主侧的桥让 `acpx` 能跨 Docker 边界驱动容器内的 Claude Code。

## 架构

```
acpx（宿主，stdio）  ──▶  ws-bridge.mjs（宿主）  ──WebSocket──▶  容器 :8080/acp
                                                                    │
                                                          spawn claude-agent-acp
                                                                    │
                                                           Claude Code（+ 工具）
                                                                    │
                                                                /workspace
                                                                    ↓
                                                          LLM（默认 DeepSeek）
```

- **容器**（`src/acp-server.mjs`）：长驻 WebSocket server，监听 `:8080`。每个连接 spawn 一个 `claude-agent-acp` 子进程，在 WS 与子进程 stdio 间桥接 NDJSON。`GET /health` 探活。
- **宿主桥**（`host/ws-bridge.mjs`）：被 `acpx` 当 stdio ACP agent 拉起，把 stdin/stdout 透传到容器的 WS 端点。**不进镜像**——跑在宿主上。
- Claude Code 以非 root 用户 `agent` 运行，写 `/workspace`（挂载）。

## 构建

基础镜像：`ubuntu:24.04`（多运行时——见[运行时](#运行时)）。

```bash
# 从仓库根
make build NAME=agent-claude-code-acp TAG=v0.1              # upstream
MIRROR=cn make build NAME=agent-claude-code-acp TAG=v0.1    # 国内镜像，同 tag
```

## 运行时

- **node** 22 / 24 / 26（nvm，默认 **24**）· **python** 3.11–3.14（uv，默认 **3.13**）· **homebrew** —— 常驻。
- **java**（Liberica）与 **go** —— 可选，按 tag 选（`-java21`、`-go1.25`）；见 build-profiles。
- 运行时用 `NODE_DEFAULT` / `PYTHON_DEFAULT` 切默认版本（login shell）。

## 镜像源（构建期）

`Dockerfile`（upstream）与 `Dockerfile.cn`（国内镜像）产出**同一个**镜像/tag，镜像源内容中性：

```
make build NAME=agent-claude-code-acp TAG=v0.1              # upstream
MIRROR=cn make build NAME=agent-claude-code-acp TAG=v0.1    # 国内，同 tag
```

## 运行

1. `cp config/settings.example.json config/settings.json`，填入 `ANTHROPIC_AUTH_TOKEN`。
2. `cp .env.example .env`（按需调整）。
3. `docker compose up -d --build`。

健康检查：`curl http://127.0.0.1:8080/health`。

## 配置

| 变量 | 默认 | 位置 | 说明 |
|---|---|---|---|
| `ANTHROPIC_BASE_URL` | `https://api.deepseek.com/anthropic` | env / settings.json | LLM 端点（Anthropic 兼容） |
| `ANTHROPIC_MODEL` | `deepseek-v4-pro` | env / settings.json | 主模型 |
| `ANTHROPIC_SMALL_MODEL` | `deepseek-v4-flash` | env / settings.json | 小模型 |
| `ANTHROPIC_AUTH_TOKEN` | — | `config/settings.json` | LLM 鉴权 token（entrypoint 注入） |
| `PROJECT` | `default` | `.env` | 挂载哪个 `./projects/<PROJECT>` 到 `/workspace` |
| `OPENCLAW_WORKSPACE` | `./workspace-openclaw` | `.env` | 宿主 OpenClaw workspace，挂到 `/openclaw-workspace` |

## 通过 acpx 接入（宿主侧）

容器跑在 `127.0.0.1:8080` 时，让 acpx 指向宿主桥：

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

然后 `acpx sandbox-claude exec "你的任务"` 即驱动容器内 Claude Code。完整 session 生命周期设计见 `docs/ACP-SESSION-DESIGN.md`。

## 安全

- 以非 root 用户 `agent` 运行。
- `no-new-privileges:true`；CPU 2 核 / 内存 4G 限制；`tmpfs /tmp:exec`。
- 端口只绑 `127.0.0.1`（不暴露到宿主外）。
- **防火墙（可选，进阶）：** `scripts/init-firewall.sh` 限制出站（仅允许 ACP + LLM HTTPS）。它需要 `iptables`，所以容器得以 **root** 跑并加 `cap_add: [NET_ADMIN]`——**未**自动接入 entrypoint（容器默认非 root）。要启用：把 `USER` 覆盖为 root、在 `docker-compose.yml` 取消 `cap_add` 注释，然后在 init 阶段调脚本。详见脚本头部。

## 备注

- 镜像里**没装** `acpx`——它是 ACP *client*，跑在宿主侧。镜像只有 `claude-agent-acp`（server 适配器）+ WS server。
- LLM 默认 DeepSeek（Anthropic 兼容）。改 `ANTHROPIC_BASE_URL` 换别的后端。
