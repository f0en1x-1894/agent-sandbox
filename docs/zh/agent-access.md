# Agent 接入方式与支持矩阵

[English](../agent-access.md) | 中文

> 本文为翻译，英文 [../agent-access.md](../agent-access.md) 为源，可能滞后。

> 整理时间 2026-07-03。coding agent 与协议演进很快，本文可能过时——使用前对关键单元格自行核实。

## 背景

`agent-sandbox` 容器命名采用 `<family>-<runtime>-<protocol>`（见 [conventions.md](conventions.md)），其中 `protocol` 是**接入方式后缀**。本文锁定 **3 种接入方式**作为命名后缀：**ACP 协议 / CLI 命令 / HTTP 接口**。

MCP 与 WebSocket **不**作为接入方式后缀：

- **MCP**：多数 agent 是 MCP *client*（调用外部工具），能原生当 MCP *server* 的极少（仅 Claude Code `claude mcp serve`）。不作为通用接入方式。
- **WebSocket**：是传输层，不是协议。ACP 的原生传输是 stdio，远程传输（HTTP/SSE/WebSocket）在 ACP spec 的 RFDS 草案中。想用 WebSocket 做多轮，标准答案是 ACP，不是裸 WS。

## 一、三种接入方式（共性）

### ACP 协议
- **特点**：开放标准（JSON-RPC 2.0），解耦 client（编辑器/编排器）与 agent。原生传输 stdio（agent 当子进程）；远程传输（HTTP/SSE/WebSocket）在草案（RFDS）。内建多轮 session 语义（`session/new`、`session/prompt`、resume、session id）、工具调用、权限、取消等标准事件。跨 agent 通用性最强。
- **适用**：多轮 agentic session；编辑器集成；编排器驱动；需要 session 续接/后台追踪；想标准化地换底层 agent。
- **代价**：较重（要常驻 server/适配器）；生态仍在 alpha，适配器版本易漂移；远程传输未定稿。

### CLI 命令
- **特点**：无 server。直接跑 agent 的非交互/headless 模式，喂 prompt 或脚本，抓 stdout 与退出码，进程退出。通常支持 `--json`/stream 结构化输出。无状态（每次新开，除非挂载 session 状态）。
- **适用**：一次性任务；CI/CD；批处理；简单 code runner；fire-and-forget；脚本化调用。
- **代价**：无多轮 session（每次重启有开销）；无持久 client 流式；并行多任务≈多容器；session 持久化要自己做。

### HTTP 接口
- **特点**：容器长驻 HTTP server，暴露自定义 API（REST + SSE 流式）。契约自定义、非标准（每个容器 API 不同）。可叠 HTTP 中间件（鉴权 / 限流 / 可观测）。
- **适用**：接入 web service / 控制面；远程 HTTP 调用；多 client 并发；需要 HTTP 鉴权 / 限流；长任务流式推送。
- **代价**：契约不标准（每容器不同）；原生带 HTTP server 的 agent 少，多数要自己 wrap；session 得自己建。

## 二、Agent 支持矩阵

> 图例：✅ 原生 · ⚠️ 靠适配器或社区 wrapper · ❌ 无 · ❓ 未核实

| Agent | ACP | CLI | HTTP | 特性（共性之外） |
|---|---|---|---|---|
| Claude Code | ⚠️ `claude-agent-acp` | ✅ `claude -p` / `--output-format` | ❌ | 额外原生 `claude mcp serve`（可同时当 MCP server 与 client）；Anthropic 原生；工具/权限模型最成熟 |
| Codex CLI | ⚠️ `codex-acp` | ✅ `codex exec` / `--json` | ❌ | 内置 sandbox 策略（`read-only`/`workspace-write`/`danger-full-access`）；`exec` 支持 resume；OpenAI 原生 |
| Gemini CLI | ✅ 原生 `--experimental-acp` | ✅ | ❌ | ⚠️ 2026-06-18 起 free/Pro/Ultra 停用 → Antigravity CLI (`agy`)；Enterprise/付费 API 不受影响 |
| Cursor | ✅ 原生 `cursor-agent acp` | ✅ `cursor-agent` | ❌ | IDE-first（Cursor 编辑器），CLI 是其 headless 形态 |
| GitHub Copilot | ✅ 原生 `copilot --acp --stdio` | ✅ | ❌ | GitHub 原生；ACP 仍 public preview |
| OpenCode | ✅ 原生 `opencode acp` | ✅ `opencode run` | ✅ `opencode serve`（OpenAPI+SSE :4096） | HTTP 是内部主干（TUI 即 server 的 client）；OpenAPI 自动生成 SDK；BYOK 75+ provider |
| Goose | ✅ 原生（ACP server） | ✅ | ⚠️ 官方称有 "API"（HTTP server 模式未完全核实） | Rust；AAIF/Linux Foundation；能反过来把 Claude Code/Codex 当 ACP provider 用；MCP client 深度集成（70+ extension）；desktop+CLI+API 三端 |
| OpenHands | ❓（registry 有列，机制未确认） | ✅ | ✅ 平台 runtime HTTP + Python SDK | 平台型（非单 agent）：runtime 沙箱 + 控制面；端到端自治；偏重 |
| Aider | ❌ | ✅ `aider --message` | ❌ | git-centric（通过 commit/diff 工作）；成熟、无 subagent；BYOK；OpenRouter 常客 |
| Cline | ✅ 原生 `cline --acp` | ✅ headless `-y` / `--json` | ❌ | VS Code 起家，CLI 2.0（2026.02）转 terminal-first；Skills/Hooks/MCP；bundled 免费 Kimi K2.5 / Minimax M2.5 |
| Kilo Code | ✅ `@kilocode/cli acp` | ✅ | ❌ | fork 自 Cline+Roo；orchestrator 模式路由到 Architect/Coder/Debugger subagent；500+ 模型；MCP marketplace；Memory Bank |
| Roo Code | ❓ | ✅ headless | ❌ | fork 自 Cline；自定义模式；Roo Cloud；SOC 2 |
| Augment Code（Auggie） | ✅ `auggie --acp` | ✅ | ❌ | 企业向；codebase 上下文索引 |
| Qwen Code | ✅ `--acp --experimental-skills` | ✅ | ❌ | 阿里巴巴；Qwen 模型；experimental skills |
| Kimi CLI | ✅ 原生 | ✅ | ❌ | Moonshot；长上下文 |
| Kiro CLI | ✅ 原生 | ✅ | ❌ | AWS 系（Kiro） |
| Factory Droid | ✅ 原生 `droid exec --output-format acp` | ✅ `droid exec` | ❌ | Factory；ACP 即其 exec 的输出格式之一 |
| Amazon Q Developer CLI | ❓（未见 ACP） | ✅ | ❌ | AWS 原生（Lambda/ECS/DynamoDB/CloudFormation）；Java 版本升级 transformation agent；安全扫描 |
| Sourcegraph Cody | ❓ | ✅（有 CLI） | ❌ | 多仓 code graph 检索；偏 assistant 而非自治 agent；企业向 |
| Devin | ❓ | ❓ | ✅（云 HTTP API） | 闭源云服务（Cognition）；无法自建容器；端到端自治 SWE |

**未单列**（ACP 注册表在列，基本是「标准 ACP+CLI，无特殊特性」形态）：Pi（`pi-acp` 适配器）、Docker cagent、Qoder CLI、Mistral Vibe（Devstral）、Junie（JetBrains）、Hermes、fast-agent 等——共性之外无突出特性。

### 横切观察

- **Claude Code 是四接入最全的**（ACP 靠适配器、CLI、外加原生 MCP-server；只差原生 HTTP）。
- **OpenCode / Goose 是多协议范本**：OpenCode 双原生 ACP+HTTP；Goose ACP 原生 + 有 API + 能调度别的 agent。
- **`-http` 原生俱乐部最小**：OpenCode / Goose / OpenHands / Devin，其余要 `-http` 得自己 wrap。
- **Aider 是「纯 CLI」代表**：无 ACP、无 HTTP，只适合 `-cli`。

## 三、来源

- ACP 适配器表：https://github.com/openclaw/acpx
- ACP agent 注册表：https://agentclientprotocol.com/get-started/agents
- ACP spec：https://agentclientprotocol.com
- ACP 远程传输 RFDS（HTTP/SSE/WebSocket）：https://agentclientprotocol.com/rfds/streamable-http-websocket-transport
- ACP 介绍（marcnuri）：https://blog.marcnuri.com/agent-client-protocol-acp-introduction
- OpenCode ACP：https://opencode.ai/docs/acp
- OpenCode Server（HTTP）：https://opencode.ai/docs/server
- Codex 非交互：https://developers.openai.com/codex/noninteractive
- Codex CLI reference：https://developers.openai.com/codex/cli/reference
- Claude Code headless：https://institute.sfeir.com/en/claude-code/claude-code-headless-mode-and-ci-cd/command-reference
- Claude Code as MCP Server：https://www.ksred.com/claude-code-as-an-mcp-server-an-interesting-capability-worth-understanding
- Goose docs：https://goose-docs.ai
- OpenHands：https://www.openhands.dev
- Cline CLI 2.0：https://testingcatalog.com/cline-drops-cli-2-0-coding-agent-powered-by-k2-5-and-m2-5-for-free
- MCP spec（transports）：https://modelcontextprotocol.io/specification/2025-06-18/basic/transports
