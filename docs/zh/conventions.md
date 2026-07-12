# 约定

[English](../conventions.md) | 中文

本仓库每个容器都遵循的契约。保持精简务实——哪条规则不划算就删掉。

## 文档语言

文档以**英文为主**；中文镜像在 `zh/<doc>.md`（同名文件，语言由目录承载），可能滞后于英文源。每个文件顶部双向链接（`English | [中文](zh/<doc>.md)` 与 `[English](../<doc>.md)`）。容器 `README.md` / `README_zh.md` 仍用后缀式（GitHub/工具要求 `README.md` 在目录根）。

## 单容器布局

```
containers/<name>/
├── Dockerfile              # 必有。可选的 Dockerfile.<mirror> 变体（如 Dockerfile.cn）；仅当缓存值得时才把重基础镜像拆成 Dockerfile.base
├── .dockerignore           # 必有。allowlist 写法（见下）
├── docker-compose.yml      # 可选。仅当容器能独立本地跑时
├── .env.example            # 可选。运行时旋钮，复制为 .env
├── README.md               # 必有。写中文则同时 README_zh.md
├── build.sh                # 可选。单容器构建助手（多数用 `NAME=<name> make build` 代替）
├── profiles.yaml           # 可选。声明本容器的构建 profile（见 build-profiles.md）
├── scripts/                # shell 辅助：entrypoint.sh、init-*.sh、版本切换等
├── src/                    # 被 COPY 进镜像并运行的应用代码（如 server .mjs）
├── tests/                  # tests/smoke.sh 让容器纳入 `make test` / CI
├── config/                 # 默认配置文件（bake 或挂载）
└── docs/                   # 本容器的设计笔记
```

必有 vs 可选是唯一重要的区分。最小容器只要 `Dockerfile` + `.dockerignore` + `README.md`。

### `scripts/` vs `src/`

- `scripts/` — shell 辅助（entrypoint、init、env 设置）。容器启动或构建时跑。
- `src/` — 镜像执行的实际应用代码（server、bridge）。被 `COPY` 进去。

别把东西全堆在目录根——shell/启动逻辑放 `scripts/`，运行时代码放 `src/`。

## 命名

目录名与镜像名遵循 `<family>-<runtime>[-<protocol>]`：

- `family` — `agent`（LLM 驱动的 coding agent）或 `exec`（代码执行运行时，无 agent 性）。
- `runtime` — 跑什么（`claude-code`、`codex`、`opencode`、`python`、`code-interpreter`…）。本身可带连字符。
- `protocol` — **接入方式**后缀。**agent 容器一律带**；**exec 容器省略**（runtime 已暗含协议）。取值：`acp` / `cli` / `http`。

三种接入方式——ACP 协议、CLI 命令、HTTP 接口——定义见 [`agent-access.md`](agent-access.md)（英文 [`../agent-access.md`](../agent-access.md)），含各 agent 原生支持情况。MCP 与 WebSocket **不**作为接入方式后缀（见该文档背景）。

示例：`agent-claude-code-acp`、`agent-codex-cli`、`agent-opencode-http`、`exec-python`、`exec-code-interpreter`。

镜像名镜像目录名：

```
${REGISTRY:+$REGISTRY/}agent-sandbox/${NAME}:${TAG}
```

- `NAME` — `containers/` 下的目录名（即完整 `<family>-<runtime>[-<protocol>]`）。
- `TAG` — 默认 `latest`。发布用 semver（`v0.1`、`v0.1.2`）。
- `REGISTRY` — 可选。本地构建留空；GitHub Container Registry 用 `ghcr.io/<owner>`，或你的阿里云 ACR。

示例：
- 本地：`agent-sandbox/agent-claude-code-acp:latest`
- GHCR：`ghcr.io/f0en1x-1894/agent-sandbox/agent-opencode-http:v0.1`

## 镜像源（`MIRROR` 环境变量 → `Dockerfile.<mirror>`）

需要大陆镜像源构建的容器，在 `Dockerfile` 之外另附一个自包含的
`Dockerfile.<mirror>`（如 `Dockerfile.cn`）。构建命令：

    MIRROR=cn make build NAME=<name>

`select_dockerfile` 在 `Dockerfile.cn` 存在时选它，否则用 `Dockerfile`。镜像源
**仅作用于构建时**——产出的镜像与 upstream 构建功能一致，使用**相同的 tag**。
当 CN 变体需要的 fetcher/URL 无法用 ARG 切换表达时用这种方式（见
`agent-claude-code-acp`）。镜像源 URL（aliyun/ghproxy/npmmirror/tuna）是设计选择，
直接在 `Dockerfile.<mirror>` 里声明，不走 build-arg。

运行时变体（java/go）与镜像源无关——它们来自构建 profile（见
[build-profiles.md](build-profiles.md)）。

## 构建 profile（`profiles.yaml`）

镜像 **tag** 选择**可选的运行时变体**（`<version>-<profile>`）。token（`java21`、`go1.25`…）在 `shared/build-profiles/axes.yaml` 中定义一次，每个容器在 `containers/<name>/profiles.yaml` 里组合。镜像源**不是** profile——它是独立的构建时事项（`MIRROR` 环境变量），见上文 [镜像源](#镜像源mirror-环境变量--dockerfilemirror)。示例：

```yaml
# containers/<name>/profiles.yaml
profiles:
  java21: { java: java21 }
```

构建：`NAME=<name> TAG=v0.1-java21 make build`。列出：`make profiles`。完整机制（tag 语法、yq 依赖、env 覆盖）：[`build-profiles.md`](build-profiles.md)。

## 构建上下文与 `.dockerignore`

构建上下文是**容器目录自身**（`containers/<name>/`），不是仓库根。上下文小、容器自洽。

`.dockerignore` 用 **allowlist** 写法——先全忽略，再放行镜像需要的：

```
**
!Dockerfile
!scripts/entrypoint.sh
!src/server.mjs
```

`Dockerfile` 每个 `COPY` 的文件/目录加一行。这是 `OpenSandbox/sandboxes/code-interpreter` 的写法，防止误带 secrets / 上下文膨胀。

## README

每个容器都有 `README.md`。写中文（本仓库作者如此）就同时加 `README_zh.md`，顶部互链。覆盖：容器是什么、怎么构建、怎么跑、env 变量、安全备注（防火墙、非 root 用户、资源限制）。

## 测试

容器提供可执行的 `tests/smoke.sh` 即纳入测试。脚本应构建镜像并断言基本行为（能跑、打印预期输出、健康端点响应）。`make test` 与 CI 自动拾取。

镜像已构建好时用 `SKIP_BUILD=1` 跳过重建（CI 用）。

## CATALOG.md

创建容器时在 `CATALOG.md` 加一行，状态变化时更新 `Status` 列。这是唯一索引——别让它漂移。

## `_template` 目录

`containers/_template/` 是可复制的骨架，演示上面所有约定。前导下划线 = 被 `make build` / `make test` / CI 跳过。见 [`add-a-container.md`](add-a-container.md)。
