# syntax=docker/dockerfile:1
# agent-claude-code-acp
# Isolated Claude Code sandbox exposed over ACP.
#
# The container runs an ACP WebSocket server on :8080 (src/acp-server.mjs),
# which spawns `claude-agent-acp` per connection. A host-side bridge
# (host/ws-bridge.mjs, NOT in this image) connects acpx (stdio) to the
# container's WS endpoint. See README.md.
FROM node:22-slim

LABEL org.opencontainers.image.description="Isolated Claude Code sandbox exposed over ACP"

# ── mirror swap (driven by build profile; see profiles.yaml + docs/build-profiles.md) ──
# USE_CN_MIRROR is set by the `mirror` axis; MIRROR_SOURCE is a contract for
# future per-source branching (currently unused — defaults to upstream/cn mix).
ARG USE_CN_MIRROR=0
ARG MIRROR_SOURCE=
RUN if [ "${USE_CN_MIRROR}" = "1" ]; then \
        rm -f /etc/apt/sources.list.d/*; \
        printf '%s\n' \
            'deb http://mirrors.aliyun.com/debian bookworm main' \
            'deb http://mirrors.aliyun.com/debian bookworm-updates main' \
            'deb http://mirrors.aliyun.com/debian-security bookworm-security main' \
            > /etc/apt/sources.list; \
    fi

# ── system deps ─────────────────────────────────────────
RUN if [ "${USE_CN_MIRROR}" = "1" ]; then \
        apt-get update -o Acquire::AllowInsecureRepositories=true \
        && apt-get install -y --no-install-recommends --allow-unauthenticated \
            ca-certificates git curl procps iptables openssh-client; \
    else \
        apt-get update \
        && apt-get install -y --no-install-recommends \
            ca-certificates git curl procps iptables openssh-client; \
    fi \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# ── npm mirror (CN only) ────────────────────────────────
RUN if [ "${USE_CN_MIRROR}" = "1" ]; then \
        npm config set registry https://mirrors.cloud.tencent.com/npm/; \
    fi

# ── Claude Code + ACP server adapter ────────────────────
RUN npm install -g @anthropic-ai/claude-code \
    && npm cache clean --force
ARG CLAUDE_AGENT_ACP_VERSION=latest
RUN npm install -g @agentclientprotocol/claude-agent-acp@${CLAUDE_AGENT_ACP_VERSION} \
    && npm cache clean --force

# ── ACP WebSocket server (src/acp-server.mjs) ───────────
RUN mkdir -p /opt/acp-server \
    && cd /opt/acp-server \
    && npm init -y \
    && npm install ws \
    && npm cache clean --force
COPY src/acp-server.mjs /opt/acp-server/acp-server.mjs

# ── LLM backend (defaults; override at runtime via env) ──
ENV ANTHROPIC_BASE_URL=https://api.deepseek.com/anthropic \
    ANTHROPIC_MODEL=deepseek-v4-pro \
    ANTHROPIC_SMALL_MODEL=deepseek-v4-flash
# ANTHROPIC_AUTH_TOKEN provided via settings.json or runtime env

# ── non-root user ───────────────────────────────────────
RUN useradd --create-home --shell /bin/bash agent \
    && mkdir -p /workspace /home/agent/.claude /home/agent/.acpx \
    && chown -R agent:agent /workspace /home/agent

# ── firewall (optional; see README) + entrypoint ───────
COPY scripts/init-firewall.sh /usr/local/bin/init-firewall.sh
COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/init-firewall.sh /usr/local/bin/entrypoint.sh

RUN chown -R agent:agent /opt/acp-server

USER agent
WORKDIR /workspace

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["node", "/opt/acp-server/acp-server.mjs"]
