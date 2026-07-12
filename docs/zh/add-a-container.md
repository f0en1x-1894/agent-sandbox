# 添加容器

[English](../add-a-container.md) | 中文

5 分钟添加一个新沙箱容器的食谱，遵循 [`conventions.md`](conventions.md)。

## 1. 复制模板

```bash
cp -r containers/_template containers/<your-name>
cd containers/<your-name>
```

名字按 `<family>-<runtime>[-<protocol>]` 取（见 [`conventions.md`](conventions.md)）：

- `family` — `agent`（LLM coding agent）或 `exec`（代码运行时，无 agent 性）。
- `runtime` — agent 或运行时（`claude-code`、`codex`、`opencode`、`python`…）。
- `protocol` — `acp` / `cli` / `http`。**agent 容器必带；exec 省略。** 你的 agent 原生支持哪种，查 [`agent-access.md`](agent-access.md)。

名字即镜像名（`agent-sandbox/<your-name>`）。示例：`agent-claude-code-acp`、`agent-codex-cli`、`exec-python`。

## 2. 改 Dockerfile

打开 `Dockerfile`，至少：

- 把 `ARG BASE_IMAGE=debian:12-slim` 改成你需要的基础镜像。
- 加你的 `RUN apt-get install ...`、`COPY`、`ENV` 等。
- 需要大陆镜像源构建时，加一个自包含的 `Dockerfile.cn`，用 `MIRROR=cn` 构建（见 [`conventions.md`](conventions.md)）。要发布运行时变体，加个 `profiles.yaml`——见 [`build-profiles.md`](build-profiles.md)。

基础镜像重、构建慢时，*可以*拆分：慢的工具链放 `Dockerfile.base`，构建一次（`docker build -f Dockerfile.base -t agent-sandbox/<name>-base .`），`Dockerfile` 里 `FROM agent-sandbox/<name>-base`。这是可选的——本仓库多个容器（如 `agent-claude-code-acp`）为简单起见只用单个 Dockerfile。

## 3. 更新 `.dockerignore`

`Dockerfile` 每个 `COPY` 的文件/目录加一行 `!<path>`。模板只放行了 `Dockerfile` 和 `scripts/entrypoint.sh`。

## 4. 补其余（按需）

- `docker-compose.yml` — 改服务名，设 `image: agent-sandbox/<name>:latest`，加端口/卷/健康检查。
- `.env.example` — 列运行时 env 变量。
- `scripts/entrypoint.sh` — 在 `exec "$@"` 前加初始化（注入鉴权、防火墙等）。形态随 protocol：`-cli` 跑一次性命令退出；`-acp` / `-http` 跑长驻 server（见 [`agent-access.md`](agent-access.md)）。
- `src/` — 应用代码放这，`COPY` 进去。
- `tests/smoke.sh` — 已是可用冒烟测试；把预期输出改成匹配你的 `CMD`。
- `README.md`（+ `README_zh.md`）— 描述容器。

## 5. 登记进目录

在 [`../../CATALOG.md`](../../CATALOG.md) 加一行：

```
| <your-name> | <一句话用途> | agent-sandbox/<name> | <base> | active | yes | yes |
```

## 6. 构建、lint、测试

```bash
NAME=<your-name> make build                  # upstream 镜像源（默认）
MIRROR=cn NAME=<your-name> make build        # 大陆镜像源（同 tag）
make lint
make test
```

提交前三个都应通过。

## 7. 提交

```bash
git add containers/<your-name> CATALOG.md
git commit -m "add <your-name> container"
```

push 后 CI 自动构建、lint、测试。
