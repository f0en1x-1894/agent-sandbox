# agent-sandbox

[English](README.md) | 中文

各种**沙箱执行环境**容器定义的目录——coding agent 运行时、代码解释器、语言沙箱之类。每个容器是一个自洽目录，布局固定；仓库根放把它们串起来的共享工具与约定。

## 心智模型

- `containers/<name>/` — 一个容器一个目录。自洽：自己的 `Dockerfile`、`.dockerignore`、`scripts/`、`tests/`、`README`。构建上下文就是该目录自身。
- `scripts/`、`shared/`、`docs/`、`Makefile` — 仓库级工具与约定，跨所有容器适用。
- `CATALOG.md` — 每个容器的索引：用途、镜像名、状态。

`tmp/` 是个草稿原型（单个 coding agent 沙箱），后续会晋升进 `containers/coding-agent/`。`OpenSandbox/sandboxes/code-interpreter`（兄弟仓库）是复杂端的参考样例。

## 快速上手

```bash
make list                 # 列出所有容器
make build                            # 构建全部（upstream 镜像源，CI 友好）
NAME=<name> make build                # 构建一个（默认 profile）
NAME=<name> TAG=v0.1-cn make build    # 在 GFW 内构建一个（CN 镜像源）
make profiles                         # 列出每个容器声明的构建 profile
make lint                 # hadolint + shellcheck（工具缺失则优雅跳过）
make test                 # 跑每个容器的 tests/smoke.sh
```

所有 `make` target 都是 `scripts/*.sh` 的薄封装——没装 `make` 就直接调脚本。

> **Windows 提示：** 脚本是 bash。在 **Git Bash** 或 **WSL** 里跑（或交给 CI）。PowerShell 里直接 `docker build -t agent-sandbox/<name> containers/<name>` 也行。

## 约定

- **镜像命名：** `agent-sandbox/<name>:<tag>`（默认 `latest`），可选 `REGISTRY` 前缀 → `ghcr.io/<owner>/agent-sandbox/<name>:<tag>`。
- **构建 profile：** 镜像 **tag** 选择变体（`<version>-<profile>`），如 `NAME=<name> TAG=v0.1-cn make build`。镜像源等 build-arg 由可组合的 profile 决定。见 [`docs/zh/build-profiles.md`](docs/zh/build-profiles.md)。
- **布局 / 加容器：** 见 [`docs/zh/conventions.md`](docs/zh/conventions.md) 和 [`docs/zh/add-a-container.md`](docs/zh/add-a-container.md)。
- **目录：** 见 [`CATALOG.md`](CATALOG.md)。

## 状态

骨架已就位；还没落真实容器。下一步：把 `tmp/` 晋升为 `containers/coding-agent/`。
