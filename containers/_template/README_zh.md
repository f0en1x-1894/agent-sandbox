# &lt;name&gt;

[English](README.md) | 中文

<!-- 把上面的 <name> 替换掉，并填充本模板。 -->

一句话描述这个沙箱容器是干什么的。

## 里头有什么

- 基础镜像：`debian:12-slim`（在 `Dockerfile` 里改 `ARG BASE_IMAGE`）
- 非 root 用户：`app`
- 关键工具：...

## 构建

```bash
# 从仓库根
NAME=<name> make build                  # upstream 镜像源（默认）
NAME=<name> TAG=v0.1-cn make build      # CN 镜像源（GFW 内）
```

## 运行

```bash
docker compose up --build        # 独立跑，走 docker-compose.yml
# 或
docker run --rm agent-sandbox/<name>:latest
```

## 配置

| Env 变量 | 默认 | 说明 |
|---|---|---|
| `USE_CN_MIRROR` | `0` | 仅构建时。`1` 换 CN apt/npm/pip 镜像源。 |

## 安全

- 以非 root 用户 `app` 运行。
- compose 里 `no-new-privileges:true`。
- 资源限制：1 CPU / 1G RAM（在 `docker-compose.yml` 里调）。
