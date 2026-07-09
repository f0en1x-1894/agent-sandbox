# syntax=docker/dockerfile:1
#
# agent-claude-code-acp — upstream variant (all upstream sources).
#
# Multi-runtime Claude Code sandbox exposed over ACP:
#   node 22/24/26 (nvm, default 24) · python 3.11-3.14 (uv, default 3.13)
#   homebrew · optional java (Liberica) + go via build-profiles build-args.
# ACP WebSocket server on :8080 (src/acp-server.mjs) spawns claude-agent-acp.
#
# CN-mirror variant: Dockerfile.cn, selected at build time via MIRROR=cn.
# Mirror is content-neutral — both files produce the same image & tag.
# Spec: docs/superpowers/specs/2026-07-08-agent-claude-code-acp-runtime-base-design.md

FROM ubuntu:24.04

LABEL org.opencontainers.image.description="Isolated Claude Code sandbox exposed over ACP"

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=UTC \
    NVM_DIR=/home/agent/.nvm \
    GOPATH=/home/agent/go \
    GOCACHE=/home/agent/.cache/go-build \
    GOROOT=/usr/local/go \
    JAVA_HOME=/usr/lib/jvm/current-java \
    NODE_DEFAULT=24 \
    PYTHON_DEFAULT=3.13 \
    PATH=/home/linuxbrew/.linuxbrew/bin:/home/agent/.local/bin:/usr/local/go/bin:/usr/lib/jvm/current-java/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    ANTHROPIC_BASE_URL=https://api.deepseek.com/anthropic \
    ANTHROPIC_MODEL=deepseek-v4-pro \
    ANTHROPIC_SMALL_MODEL=deepseek-v4-flash

# ── system packages ─────────────────────────────────────────────────────
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates git curl wget gnupg unzip tar gzip xz-utils bzip2 zstd \
        jq openssh-client file sqlite3 tmux fd-find ripgrep tzdata procps iptables \
        build-essential pkg-config python3 python3-pip python3-venv \
    && rm -rf /var/lib/apt/lists/*

# ── java (Liberica JDK) — only when JAVA_VERSION is set (P2 axis) ───────
ARG JAVA_VERSION=
RUN if [ -n "${JAVA_VERSION:-}" ]; then \
        install -d -m 0755 /etc/apt/keyrings; \
        curl -fsSL https://download.bell-sw.com/pki/GPG-KEY-bellsoft \
            | gpg --dearmor -o /etc/apt/keyrings/bellsoft.gpg; \
        echo "deb [signed-by=/etc/apt/keyrings/bellsoft.gpg] https://apt.bell-sw.com stable main" \
            > /etc/apt/sources.list.d/bellsoft.list; \
        apt-get update; \
        apt-get install -y --no-install-recommends "bellsoft-java${JAVA_VERSION}" maven; \
        rm -rf /var/lib/apt/lists/*; \
        jh="$(find /usr/lib/jvm -maxdepth 1 -type d -name "bellsoft-java${JAVA_VERSION}*" | sort | tail -1)"; \
        [ -n "$jh" ] && ln -sf "$jh" /usr/lib/jvm/current-java; \
    fi

# ── go — only when GO_VERSION is set (P2 axis) ──────────────────────────
ARG GO_VERSION=
RUN if [ -n "${GO_VERSION:-}" ]; then \
        arch="$(dpkg --print-architecture)"; \
        curl -fsSL "https://go.dev/dl/go${GO_VERSION}.linux-${arch}.tar.gz" | tar -C /usr/local -xz; \
    fi

# ── non-root user (UID 1000) + workspace + acp-server dir ───────────────
# ubuntu:24.04 ships with a default `ubuntu` user (UID/GID 1000); remove it so
# `agent` can claim UID 1000 as required by the spec (no sudo anywhere).
RUN userdel --remove ubuntu 2>/dev/null; \
    groupdel ubuntu 2>/dev/null || true; \
    useradd --create-home --shell /bin/bash --uid 1000 agent \
    && mkdir -p /workspace /home/agent/.claude /home/agent/.acpx /opt/acp-server \
    && chown -R agent:agent /workspace /home/agent /opt/acp-server

# ── homebrew (Linuxbrew) — official "install elsewhere" tarball, chown agent ─
# Why not the installer: Homebrew's install.sh refuses root by design, so we
# place the tree directly (as root) then chown to agent. The tarball method is
# Homebrew's own documented "install Homebrew elsewhere" path (spec §10②) and is
# leaner than git clone (no .git). `brew install <tool>` works via the formulae
# API (brew >=4.0); only `brew update` (refresh brew itself) needs git — not
# required in a sandbox. Fall back to git clone if you need `brew update`.
RUN mkdir -p /home/linuxbrew/.linuxbrew \
    && curl -fsSL https://github.com/Homebrew/brew/tarball/master \
        | tar xz --strip 1 -C /home/linuxbrew/.linuxbrew \
    && chown -R agent:agent /home/linuxbrew

# ── copy entrypoint / firewall / runtime profile / acp-server ───────────
COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh
COPY scripts/init-firewall.sh /usr/local/bin/init-firewall.sh
COPY scripts/sandbox-runtimes.sh /etc/profile.d/sandbox-runtimes.sh
COPY src/acp-server.mjs /opt/acp-server/acp-server.mjs
RUN chmod +x /usr/local/bin/entrypoint.sh /usr/local/bin/init-firewall.sh /etc/profile.d/sandbox-runtimes.sh

# ── runtime toolchains (installed as the agent user) ────────────────────
USER agent
WORKDIR /home/agent

# Build-network resilience: curl/git do not self-retry transient network
# errors. Give curl aggressive retry tolerances (read by every plain `curl`
# below, including nvm's node-binary downloads) and relax git's low-speed
# abort so toolchain installs recover instead of failing. (~/.curlrc persists
# into the image; retrying transient connection errors is harmless for a
# sandbox runtime.)
RUN printf '%s\n' 'retry = 12' 'retry-delay = 2' 'retry-max-time = 900' 'retry-connrefused' > /home/agent/.curlrc \
    && git config --global http.lowSpeedLimit 0 \
    && git config --global http.lowSpeedTime 600 \
    && git config --global http.postBuffer 524288000

# node 22/24/26 via nvm (default 24) + corepack (pnpm/yarn).
# Pin nvm v0.40.1; bump if the install fails (upstream moves tags over time).
# The installer's internal `git clone` of the nvm repo is wrapped in a retry
# loop because git does not self-retry transient network errors (curl does,
# via ~/.curlrc above, but git ignores it).
RUN for i in 1 2 3 4 5; do \
        curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh -o /tmp/nvm-install.sh \
        && bash /tmp/nvm-install.sh && break; \
        echo "=> nvm install attempt $i failed; retrying in 5s"; sleep 5; \
    done \
    && . "$NVM_DIR/nvm.sh" \
    && nvm install 22 && nvm install 24 && nvm install 26 \
    && nvm alias default 24 \
    && nvm use 24 \
    && corepack enable

# python 3.11-3.14 via uv (default 3.13); uv itself bootstrapped from ubuntu pip
# (--break-system-packages bypasses noble's PEP 668 guard; harmless for a tool).
RUN pip install --user --no-cache-dir --break-system-packages uv \
    && uv python install 3.11 3.12 3.13 3.14

# claude-code + claude-agent-acp (node 24 npm global)
RUN . "$NVM_DIR/nvm.sh" && nvm use 24 \
    && npm install -g @anthropic-ai/claude-code @agentclientprotocol/claude-agent-acp \
    && npm cache clean --force

# acp-server runtime deps (ws) — local install in /opt/acp-server (agent-owned)
RUN cd /opt/acp-server \
    && . "$NVM_DIR/nvm.sh" && nvm use 24 \
    && npm init -y \
    && npm install ws \
    && npm cache clean --force

# ── default-version symlinks (root) ─────────────────────────────────────
# Bake node 24 + python 3.13 into /usr/local/bin so EVERY process/shell
# (CMD, entrypoint, `docker exec`, agent subshells) resolves the defaults
# without nvm/uv runtime setup. Login shells additionally switch versions via
# /etc/profile.d/sandbox-runtimes.sh. Globs resolve the patch-versioned dirs.
USER root
RUN node_bin="$(echo /home/agent/.nvm/versions/node/v24.*/bin)"; \
    if [ -d "$node_bin" ]; then \
        for b in node npm npx corepack claude claude-agent-acp; do \
            [ -e "$node_bin/$b" ] && ln -sf "$node_bin/$b" "/usr/local/bin/$b" || true; \
        done; \
    fi; \
    py="$(echo /home/agent/.local/share/uv/python/cpython-3.13.*-linux-*/bin/python3.13)"; \
    if [ -x "$py" ]; then \
        ln -sf "$py" /usr/local/bin/python3; \
        ln -sf "$py" /usr/local/bin/python; \
        [ -e "$(dirname "$py")/pip3" ] && ln -sf "$(dirname "$py")/pip3" /usr/local/bin/pip3 || true; \
    fi

# ── drop build-only retry config so the runtime image ships default curl/git ─
# The build-only ~/.curlrc / ~/.gitconfig remain in a lower layer but are
# absent from the merged runtime view.
USER root
RUN rm -f /home/agent/.curlrc /home/agent/.gitconfig /tmp/nvm-install.sh

USER agent
WORKDIR /workspace

EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["node", "/opt/acp-server/acp-server.mjs"]
