# syntax=docker/dockerfile:1
# Template sandbox container (upstream sources).
# Copy this directory to containers/<your-name>/ and edit. See docs/conventions.md.
# Mainland-mirror variant: build with MIRROR=cn (selects Dockerfile.cn).

ARG BASE_IMAGE=debian:12-slim
FROM ${BASE_IMAGE}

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
