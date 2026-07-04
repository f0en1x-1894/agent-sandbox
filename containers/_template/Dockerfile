# syntax=docker/dockerfile:1
# Template sandbox container.
# Copy this directory to containers/<your-name>/ and edit. See docs/conventions.md.

ARG BASE_IMAGE=debian:12-slim
FROM ${BASE_IMAGE}

# Mirror swap — off by default so the image builds anywhere / in CI.
# Build variants come from the tag/profile system (see ../../docs/build-profiles.md).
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

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
    && rm -rf /var/lib/apt/lists/*

# Non-root user
ARG APP_USER=app
RUN useradd --create-home --shell /bin/bash "${APP_USER}" \
    && mkdir -p /workspace \
    && chown -R "${APP_USER}:${APP_USER}" "/home/${APP_USER}" /workspace

COPY scripts/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

USER ${APP_USER}
WORKDIR /workspace

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["echo", "agent-sandbox template container ready"]
