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
MIRROR=cn NAME=<name> make build        # 用国内镜像源构建（同 tag）
```

## 运行

```bash
docker compose up --build        # 独立跑，走 docker-compose.yml
# 或
docker run --rm agent-sandbox/<name>:latest
```

## 配置

运行时环境变量：见 [`.env.example`](.env.example)。

## 安全

- 以非 root 用户 `app` 运行。
- compose 里 `no-new-privileges:true`。
- 资源限制：1 CPU / 1G RAM（在 `docker-compose.yml` 里调）。
