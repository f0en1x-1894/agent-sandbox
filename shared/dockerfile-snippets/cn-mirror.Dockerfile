# syntax=docker/dockerfile:1
# CN mirror swap snippet — paste into your Dockerfile when you need to build
# behind the GFW. Gated by ARG USE_CN_MIRROR (default 0 = upstream), so the
# SAME Dockerfile builds anywhere. Build variants now come from the tag/profile
# system — build with: NAME=<name> TAG=v0.1-cn make build
# (see ../../docs/build-profiles.md). Under the hood that passes
# --build-arg USE_CN_MIRROR=1.
#
# Mirrors used:
#   apt  -> mirrors.aliyun.com (Debian bookworm; adjust suite for other distros)
#   npm  -> mirrors.cloud.tencent.com
#   pip  -> mirrors.cloud.tencent.com
#
# MIRROR_SOURCE is declared for the profile contract (the cn-alibaba profile
# sets it); per-source switching inside the Dockerfile is deferred.

ARG USE_CN_MIRROR=0
ARG MIRROR_SOURCE=

# apt: rewrite sources.list (Debian bookworm). For Ubuntu, swap the lines for
# mirrors.aliyun.com/ubuntu <suite> main restricted universe multiverse etc.
RUN if [ "${USE_CN_MIRROR}" = "1" ]; then \
        rm -f /etc/apt/sources.list.d/*; \
        printf '%s\n' \
            'deb http://mirrors.aliyun.com/debian bookworm main' \
            'deb http://mirrors.aliyun.com/debian bookworm-updates main' \
            'deb http://mirrors.aliyun.com/debian-security bookworm-security main' \
            > /etc/apt/sources.list; \
    fi

# npm + pip: write config files so the registry override persists for any
# downstream RUN that calls npm/pip. (ENV can't do == "1" equality, so do it
# in RUN via config files instead of ENV ${USE_CN_MIRROR:+...}.)
RUN if [ "${USE_CN_MIRROR}" = "1" ]; then \
        if command -v npm >/dev/null 2>&1; then \
            npm config set registry https://mirrors.cloud.tencent.com/npm/; \
        fi; \
        if command -v pip >/dev/null 2>&1 || command -v pip3 >/dev/null 2>&1; then \
            mkdir -p /etc/pip.conf.d; \
            printf '[global]\nindex-url = https://mirrors.cloud.tencent.com/pypi/simple/\ntrusted-host = mirrors.cloud.tencent.com\n' \
                > /etc/pip.conf; \
        fi; \
    fi
