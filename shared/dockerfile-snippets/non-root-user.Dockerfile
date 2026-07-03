# syntax=docker/dockerfile:1
# Non-root user snippet. Paste near the end of your Dockerfile, before USER.
#
# Creates a non-root user (default `app`), prepares /workspace, and drops
# privileges. Override the username with --build-arg APP_USER=<name>.

ARG APP_USER=app
RUN useradd --create-home --shell /bin/bash "${APP_USER}" \
    && mkdir -p /workspace \
    && chown -R "${APP_USER}:${APP_USER}" "/home/${APP_USER}" /workspace

USER ${APP_USER}
WORKDIR /workspace
