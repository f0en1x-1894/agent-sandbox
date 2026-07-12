# agent-sandbox

[English](README.md) | 中文

各种**沙箱执行环境**容器定义的目录——coding agent 运行时、代码解释器、语言沙箱之类。每个容器是一个自洽目录，布局固定；仓库根放把它们串起来的共享工具与约定。

## 心智模型

- `containers/<name>/` — 一个容器一个目录。自洽：自己的 `Dockerfile`、`.dockerignore`、`scripts/`、`tests/`、`README`。构建上下文就是该目录自身。
- `scripts/`、`shared/`、`docs/`、`Makefile` — 仓库级工具与约定，跨所有容器适用。
- `CATALOG.md` — 每个容器的索引：用途、镜像名、状态。

第一个真实容器已落地：`containers/` 下的 `agent-claude-code-acp`（基于 ACP 的隔离 Claude Code 沙箱）。`OpenSandbox/sandboxes/code-interpreter`（兄弟仓库）是复杂端的参考样例。

## 快速上手

```bash
make list                 # 列出所有容器
make build                            # 构建全部（upstream 镜像源，CI 友好）
NAME=<name> make build                # 构建一个（默认 profile）
MIRROR=cn NAME=<name> make build      # 用国内镜像源构建（同 tag）
make profiles                         # 列出每个容器声明的构建 profile
make lint                 # hadolint + shellcheck（工具缺失则优雅跳过）
make test                 # 跑每个容器的 tests/smoke.sh
```

所有 `make` target 都是 `scripts/*.sh` 的薄封装——没装 `make` 就直接调脚本。

> **Windows 提示：** 脚本是 bash。在 **Git Bash** 或 **WSL** 里跑（或交给 CI）。PowerShell 里直接 `docker build -t agent-sandbox/<name> containers/<name>` 也行。

## 约定

- **镜像命名：** `agent-sandbox/<name>:<tag>`（默认 `latest`），可选 `REGISTRY` 前缀 → `ghcr.io/<owner>/agent-sandbox/<name>:<tag>`。
- **构建 profile：** 镜像 **tag** 选择可选运行时变体（`<version>-<profile>`），如 `NAME=<name> TAG=v0.1-java21 make build`。国内镜像源是独立的构建期开关：`MIRROR=cn NAME=<name> make build`（同 tag）。见 [`docs/zh/build-profiles.md`](docs/zh/build-profiles.md)。
- **布局 / 加容器：** 见 [`docs/zh/conventions.md`](docs/zh/conventions.md) 和 [`docs/zh/add-a-container.md`](docs/zh/add-a-container.md)。
- **目录：** 见 [`CATALOG.md`](CATALOG.md)。

## 状态

已落地一个真实容器（`agent-claude-code-acp`，active）；`python-sandbox`、`code-interpreter` 为 planned。完整状态见 [`CATALOG.md`](CATALOG.md)。
