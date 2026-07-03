# ACP Session 管理方案梳理

> 整理时间：2026-06-26
> 背景：在 Docker 隔离的 Claude Code 环境中，通过 ACP 协议驱动 coding agent 处理 GitHub issue/PR 任务

---

## 一、基础设施：Docker Sandbox

### 镜像
- `coding-agent-sandbox:latest`（~830MB），基于 `node:22-slim`
- 内容：Claude Code 2.1.187 + acpx 0.11.2 + Superpowers v6.0.3
- 非 root 用户 `agent`
- 阿里云 apt 镜像 + 腾讯云 npm 镜像

### 容器配置（`sandbox/docker-compose.yml`）
- 容器名：`sandbox-acp`
- 命令：`node /opt/acp-server/acp-server.mjs`（ACP server 常驻）
- 端口：`127.0.0.1:8080`
- 挂载：
  - `./projects/$PROJECT:/workspace:rw` — 工作区
  - `./config/settings.json` → Claude Code 配置（只读）
  - `sandbox-claude-data` → session 持久化
  - OpenClaw workspace → 可读写（跨容器协作）
- 安全：
  - `no-new-privileges:true`
  - `read_only: false`（因 ACP server 需写临时文件）
  - `tmpfs: /tmp:exec`
  - CPU 2 核 / 内存 4G 上限
- 健康检查：`curl -sf http://localhost:8080/health`

### LLM 配置（`sandbox/config/settings.json`）
- 指向 DeepSeek Anthropic 兼容端点
- 主模型：`deepseek-v4-pro`
- 小模型：`deepseek-v4-flash`
- 语言：`zh-CN`

### 手动使用
```bash
docker exec -e ANTHROPIC_BASE_URL=https://api.deepseek.com/anthropic \
  -e ANTHROPIC_AUTH_TOKEN=$(node -p "require('./catalog.json').providers.deepseek.apiKey") \
  -e ANTHROPIC_MODEL=deepseek-v4-pro \
  sandbox-relay \
  acpx --approve-all --max-turns 20 claude prompt --session cc-relay "你的消息"
```

---

## 二、/cc 转发实验（已搁置）

### 目标
在微信/飞书实现 `/cc` 前缀消息**零 LLM 转发**到容器 Claude Code——跳过 agent LLM 调用，直接把消息丢给 Claude Code，结果返回聊天。

### 尝试过的方案

| # | 方案 | 结果 | 原因 |
|---|---|---|---|
| 1 | 插件 hook `inbound_claim` | ❌ 不触发 | 当前版本未实现此 hook |
| 2 | 插件 hook `before_agent_reply` | ❌ 不触发 | 当前版本未实现此 hook |
| 3 | 插件 hook `before_dispatch` + `text` 返回 | ❌ text 不送达 | hook 触发了但返回值被忽略 |
| 4 | 内部 hook `message:received` + `event.messages.push()` | ❌ push 不送达 | 文档说可以，实测不行 |
| 5 | 内部 hook `message:preprocessed` + push | ❌ 同上 | 比 `message:received` 更晚触发，但 push 仍然无效 |
| 6 | Tool 方案（`cc_relay` 工具） | ✅ 可行 | agent 收 `/cc`，调工具转发，返回结果 |

### 结论
- **零 LLM 转发不可行** — 所有 hook 路径要么不触发，要么无法返回 reply
- **Tool 方案可行但不满足要求** — 每次路由成本 ~100 token，且必须经过 agent LLM
- **飞书路径差异** — 飞书会把 `/cc` 当 ACP 命令路由，导致 background task 失败
- **状态：搁置** — 等待 OpenClaw 后续版本支持 hook reply

---

## 三、ACP Session 生命周期问题

### 核心问题
Claude Code 在 ACP 模式下，处理完一轮对话后**不会自然退出**。进程保持活着，回到等待状态，等下一条输入。它不会自己判断"任务做完了，我该退出了"。

### 这意味着
1. **不能靠进程退出判断完成** — 进程一直活着
2. **需要外部机制检测完成 + 主动终止** — poller 模式
3. **需要兜底防止 runaway** — max-turns + 超时

---

## 四、Poller 设计方案

### 两层检测架构

| 层 | 机制 | 信号 | 触发动作 |
|---|---|---|---|
| **主动探测** | 定期查 session 状态 | `sessions_history` 拉最近消息 | 检测到完成迹象 → 主动终止；空转（N 分钟无新消息）→ 超时兜底 |
| **被动兜底** | 扫 issue comment | `🤖 completed` comment 出现 | 锚点确认，与主动探测交叉验证 |

### 主动探测可用的 OpenClaw 工具

| 工具 | 用途 | 关键指标 |
|---|---|---|
| `subagents list` / `sessions_list` | 查 session 存活 | session 不在列表 = 已结束 |
| `sessions_history` | 拉对话历史 | 最近消息内容 → 判断进度 |
| `session_status` | token 用量 + 运行时间 | token 不涨 = 空转 |

### 设计要点
- `🤖 completed` comment 是**确认信号**而非**唯一信号** — agent 忘了发 comment 也能通过 history 判断
- 空转检测：token 不涨 + 无新消息 → 超时终止
- `acpx --max-turns` 限制最大轮次 — 跑疯了能收住

### 执行方式：独立容器 Web Service

管理平台作为独立容器（`sandbox-admin`）运行，是一个常驻 web service。内部包含：
- HTTP 服务（Web UI + API）
- 内部定时任务调度器（替代外部 cron）
- Webhook 接收端点
- 状态存储（SQLite/PostgreSQL）

定时任务和 webhook 触发都在 web service 内部处理，不依赖外部 cron 或 OpenClaw heartbeat。后续还会承载用户体系、系统配置等管理功能，需要 Web 界面交互。

---

## 五、Prompt 模板设计（待讨论）

### 已知要求
- 不能只给 issue 描述 — 得带上行为规则
- 需要包含：完成后做什么、怎么发 comment、什么情况算完成
- 模板是整个流程能跑起来的关键之一

### 待设计内容
- [ ] 任务描述注入格式
- [ ] 行为规则（完成信号、comment 格式）
- [ ] 约束条件（不碰哪些文件、不做什么操作）
- [ ] 上下文（repo 结构、相关 issue 链接）

---

## 六、系统组件总览

### 架构图

```
                    ┌──────────────────────────┐
                    │       GitHub             │
                    │  (issues / PRs / comments)│
                    └────────┬─────────────────┘
                             │ webhook
                             ↓
┌────────────┐      ┌──────────────────┐      ┌──────────────────┐
│  OpenClaw   │      │  Admin Service    │      │  ACP Sandbox     │
│  Gateway    │◄────►│  Container        │─────►│  Container       │
│             │      │                   │      │                  │
│ session mgmt│      │ - Web UI          │      │ - ACP Server     │
│ agent routing│     │ - 用户体系        │      │ - Claude Code    │
│ chat bridge │      │ - 系统配置        │      │ - acpx           │
│             │      │ - webhook listener│      │ - Superpowers    │
│             │      │ - 定时任务调度    │      │                  │
│             │      │ - session monitor │      │                  │
│             │      │ - state store     │      │                  │
└────────────┘      └────────┬──────────┘      └────────┬─────────┘
                             │                          │
                             │    ┌─────────────────┐  │
                             └───►│  DeepSeek API   │◄─┘
                                  │  (LLM inference) │  │
                                  └─────────────────┘  │
                                                       │
                              ┌──────────────────────────┘
                              ↓
                    ┌──────────────────┐
                    │  Project Workspace│
                    │  (mounted volume) │
                    └──────────────────┘
```

### 各组件职责

#### 1. ACP Sandbox 容器（`sandbox-acp`）

**角色：** 执行者。干活的。

| 职责 | 说明 |
|---|---|
| 运行 ACP Server | `node /opt/acp-server/acp-server.mjs`，端口 8080 常驻 |
| 执行 coding 任务 | Claude Code 通过 acpx 接收 prompt，在 workspace 里读写代码 |
| 健康上报 | `/health` 端点供管理平台探活 |
| 资源隔离 | CPU 2 核 / 4G 内存上限，`no-new-privileges` |

**不负责：**
- 自己的生命周期管理（不自己退出，由管理平台终止）
- 任务调度（不主动拉任务，等管理平台投喂）
- 状态上报到 GitHub（由管理平台代发 comment）

---

#### 2. 管理平台容器（`sandbox-admin`）

**角色：** 管理平台。整个系统的控制中心 + 用户交互入口。

这不是一个单纯的 poller，而是一个常驻 web service。Poller（session 监控）只是其中一个功能模块。

| 职责 | 说明 |
|---|---|
| **Web UI** | 用户登录、系统配置、session 状态查看、任务管理界面 |
| **用户体系** | 用户注册/登录/鉴权、角色权限（admin/operator/viewer）|
| **系统配置** | 容器配置、LLM 模型配置、GitHub 集成配置、prompt 模板管理 |
| **Webhook 监听** | 接收 GitHub webhook（issue assigned/labeled、comment created），触发任务分配 |
| **定时任务调度** | 内部 cron 式调度器：session 状态轮询、超时清理、健康检查 |
| **Session 生命周期管理** | spawn 新 ACP session → 监控运行状态 → 检测完成 → 主动终止 |
| **主动探测** | 定时任务定期调 OpenClaw API（`sessions_history`、`session_status`）拉取活跃 session 状态 |
| **完成判定** | 两层：主动探测（history 分析 + token 空转检测）+ 被动锚点（`🤖 completed` comment） |
| **超时兜底** | session 运行超时 / `--max-turns` 触发 → 强制终止 |
| **状态存储** | SQLite/PostgreSQL：用户表、活跃 session 表、任务→session 映射、配置表、历史决策日志 |
| **GitHub 代理** | 代发完成 comment、状态更新到 issue |
| **Prompt 注入** | 接到任务后，用模板组装 prompt，通过 ACP 协议投喂给 sandbox |

**关键接口：**
- 入：GitHub webhook（HTTP POST）、Web UI（HTTP/WS）
- 出：ACP Server API（容器间网络）、OpenClaw API、GitHub API
- 自身：健康端点、状态查询 API、管理 API

---

#### 3. OpenClaw Gateway

**角色：** 基础设施。提供 session 管理和聊天路由的底座。

| 职责 | 说明 |
|---|---|
| Session 管理 | 创建/查询/终止 session，`sessions_list`、`sessions_history`、`session_status` 等 API |
| Agent 路由 | 聊天消息路由到对应 agent（geek/main/小智/小满） |
| Chat bridge | 微信/飞书等渠道的消息收发 |
| 工具策略 | 工具权限、安全策略的执行层 |

**不负责：**
- ACP session 内部的任务执行逻辑
- GitHub webhook 处理
- Coding agent 的 prompt 组装

---

#### 4. DeepSeek API（外部）

**角色：** LLM 推理后端。

| 职责 | 说明 |
|---|---|
| 推理服务 | Claude Code 的 Anthropic 兼容端点，实际走 DeepSeek 模型 |
| 模型 | 主：`deepseek-v4-pro`，小：`deepseek-v4-flash` |

---

#### 5. GitHub（外部）

**角色：** 任务源 + 状态公告板。

| 职责 | 说明 |
|---|---|
| 任务来源 | issue/PR 的创建、分配、标签变更触发 webhook |
| 完成确认 | 管理平台代发 `🤖 completed` comment 到 issue |
| 结果展示 | PR review、code comment 等 |

---

### 组件间数据流

```
1. 触发：GitHub issue 被分配 → webhook → 管理平台
2. 分配：管理平台组装 prompt → 通过 ACP 协议 spawn session → Sandbox 开始执行
3. 监控：管理平台定时任务查 OpenClaw API → 拉 session history → 判断进度
4. 完成：Sandbox 在 prompt 指示下发 `🤖 completed` comment → 管理平台下次 sweep 确认
         或：管理平台通过 history 判断已完成 → 主动终止 session
5. 兜底：超时 / max-turns 触发 → 管理平台强制终止
6. 清理：管理平台更新状态存储 → 代发完成 comment → 释放 session 资源
```

---

## 七、ACP Runtime 方案（已验证可用）

### 背景

前面四、五两节设计的 Poller 方案是基于「容器内 ACP server 常驻 + 外部管理平台容器管理生命周期」的架构。在实际推进中发现，OpenClaw 原生的 ACP runtime 可以直接驱动容器内的 Claude Code，管理平台的 session 监控可以简化。

关键在于：OpenClaw 的 `sessions_spawn(runtime="acp")` 内部走 acpx，而 acpx 可以通过自定义 agent 配置连接到容器内的 ACP WebSocket server。这条链路完整跑通，session 生命周期可以由 OpenClaw 原生管理 + 管理平台补充监控。

### 链路架构

```
┌─────────────────────────────────────────┐
│  OpenClaw Gateway                       │
│  sessions_spawn(runtime="acp",          │
│    agentId="sandbox-claude")            │
│  ┌───────────────────────────────────┐  │
│  │ acpx (@openclaw/acpx plugin)      │  │
│  │ 读取 ~/.acpx/config.json          │  │
│  │ agent "sandbox-claude" →          │  │
│  │   node ws-bridge.mjs (stdio)      │  │
│  └──────────────┬────────────────────┘  │
└─────────────────┼───────────────────────┘
                  │ stdio NDJSON
                  ↓
┌─────────────────────────────────────────┐
│  ws-bridge.mjs (宿主机进程)              │
│  stdio ↔ WebSocket 桥接                 │
│  连接 ws://127.0.0.1:8080/acp           │
└─────────────────┬───────────────────────┘
                  │ WebSocket
                  ↓
┌─────────────────────────────────────────┐
│  Docker Container: sandbox-acp          │
│  ┌─────────────────────────────────┐    │
│  │ acp-server.mjs (常驻, :8080)    │    │
│  │ 接受 WS 连接 → spawn            │    │
│  │   claude-agent-acp (子进程)     │    │
│  └──────────────┬──────────────────┘    │
│  ┌──────────────┴──────────────────┐    │
│  │ Claude Code + acpx + Superpowers│    │
│  │ 读写 /workspace (挂载卷)        │    │
│  └─────────────────────────────────┘    │
└─────────────────────────────────────────┘
                  │
                  ↓
          DeepSeek API (Anthropic 兼容端点)
```

### 配置详情

#### 1. OpenClaw ACP 配置（`~/.openclaw/openclaw.json`）

```json
{
  "acp": {
    "enabled": true,
    "backend": "acpx",
    "defaultAgent": "sandbox-claude",
    "allowedAgents": ["sandbox-claude"],
    "maxConcurrentSessions": 4,
    "runtime": {
      "ttlMinutes": 120
    }
  }
}
```

- `defaultAgent: "sandbox-claude"` — 默认 ACP agent，指向容器内 Claude Code
- `maxConcurrentSessions: 4` — 最多 4 个并发 ACP session
- `ttlMinutes: 120` — session 2 小时自动过期

#### 2. acpx Agent 配置（`~/.acpx/config.json`）

```json
{
  "defaultAgent": "sandbox-claude",
  "defaultPermissions": "approve-all",
  "nonInteractivePermissions": "deny",
  "authPolicy": "skip",
  "agents": {
    "sandbox-claude": {
      "command": "node",
      "args": ["/home/<user>/.openclaw/<workspace>/sandbox/ws-bridge.mjs"]
    }
  }
}
```

- 自定义 agent `sandbox-claude`，命令是宿主机的 `ws-bridge.mjs`
- `ws-bridge.mjs` 作为 stdio↔WebSocket 桥：acpx 以 stdio 协议 spawn 它，它把 stdin/stdout 透传到容器的 WebSocket
- `approve-all` — 非交互模式下自动批准工具调用
- `authPolicy: "skip"` — 跳过认证（容器内已隔离）

#### 3. 容器内 ACP Server（`sandbox/acp-server.mjs`）

- 常驻进程，监听 `0.0.0.0:8080`
- WebSocket 端点：`ws://0.0.0.0:8080/acp`
- 每个连接 spawn 一个 `claude-agent-acp` 子进程，桥接 NDJSON
- 健康检查：`GET /health`
- 最大 8 个并发连接

#### 4. 宿主机 WebSocket 桥（`sandbox/ws-bridge.mjs`）

- 被 acpx 作为 stdio agent spawn
- 连接 `ws://127.0.0.1:8080/acp`（容器映射端口）
- stdin → WebSocket，WebSocket → stdout
- 实现了背压处理和优雅关闭

### 使用方式

#### 方式一：sessions_spawn（推荐）

在 OpenClaw agent 会话中直接 spawn：

```json
{
  "task": "在 /workspace 中修复 issue #42 的 bug",
  "runtime": "acp",
  "agentId": "sandbox-claude",
  "mode": "run"
}
```

- `mode: "run"` — 一次性运行，完成后自动清理
- 也可用 `mode: "session"` 持久化 session
- spawn 后用 `sessions_yield` 等待完成
- 结果自动推送回当前会话

#### 方式二：直接 acpx（调试用）

```bash
# 一次性执行
ACPX_CMD=~/.openclaw/npm/projects/openclaw-acpx-052d680d6d/node_modules/.bin/acpx
$ACPX_CMD sandbox-claude exec --format quiet "修复 issue #42"

# 持久 session
$ACPX_CMD sandbox-claude sessions new --name test-1
$ACPX_CMD sandbox-claude -s test-1 --format quiet "继续修复"
$ACPX_CMD sandbox-claude sessions close test-1
```

### Session 生命周期管理

与第四节 Poller 方案不同，ACP runtime 方案中 session 生命周期由 OpenClaw 原生管理：

| 生命周期阶段 | 管理方 | 机制 |
|---|---|---|
| 创建 | OpenClaw | `sessions_spawn` 自动创建 |
| 监控 | OpenClaw | 内部 session 状态追踪 |
| 完成 | acpx / agent | 任务完成后 acpx 进程退出，session 自动结束 |
| 超时 | OpenClaw | `ttlMinutes: 120` 自动过期 |
| 清理 | OpenClaw | `mode: "run"` 自动清理；`mode: "session"` 手动清理 |
| 强制终止 | OpenClaw / 用户 | session kill 或容器重启 |

**关键区别**：ACP runtime 方案下 acpx 驱动的 `claude-agent-acp` 进程在任务完成后会自然退出，OpenClaw 能感知到进程退出并标记 session 完成。管理平台仍然作为补充监控层（空转检测、超时兜底、GitHub 回写），但不需要自己判断进程退出。

### 安全边界

| 层 | 措施 |
|---|---|
| 容器 | `no-new-privileges`、CPU/内存限制、`read_only` 尽可能开启 |
| 网络 | 容器防火墙 `init-firewall.sh`，仅允许 DeepSeek API 出站 |
| 文件 | 项目挂载 `:rw`，OpenClaw workspace 挂载 `:rw`，配置 `:ro` |
| 权限 | acpx `approve-all`（容器内隔离，不涉及宿主） |
| 超时 | OpenClaw `ttlMinutes: 120` + acpx `--max-turns` |

### 与管理平台的关系

第四节、第五节设计的 Poller 方案，其核心功能（session 监控、完成判定、超时兜底）被纳入管理平台（`sandbox-admin`）作为内部模块运行。webhook 触发和定时任务调度都由管理平台内部处理。同时管理平台还承载用户体系、系统配置等管理功能，需要 Web 界面交互。

| 原 Poller 功能 | 管理平台中的实现 |
|---|---|
| 独立 Poller 容器 | ✅ 升级为管理平台容器，承载更多职责 |
| 主动探测 session 状态 | 管理平台内部定时任务模块 |
| 空转检测 + 超时兜底 | 管理平台定时任务 + OpenClaw `ttlMinutes` + acpx `--max-turns` 三重保障 |
| GitHub webhook 监听 | 管理平台 web 服务直接接收 |
| Prompt 模板组装 | 管理平台 prompt 模板管理 + 组装 |
| 代发 GitHub comment | 管理平台通过 GitHub API 代发 |
| 用户体系 / 系统配置 | 管理平台 Web UI + 后端 API（新增） |

---

## 八、当前状态总结

| 模块 | 状态 |
|---|---|
| Docker Sandbox 容器 | ✅ 已搭建，运行中 (healthy) |
| LLM 配置（DeepSeek） | ✅ 已配置 |
| 容器内 ACP Server | ✅ 已实现，`acp-server.mjs` 常驻 |
| 宿主机 ws-bridge | ✅ 已实现，stdio↔WebSocket 桥 |
| acpx Agent 配置 | ✅ 已配置，`sandbox-claude` 自定义 agent |
| OpenClaw ACP runtime | ✅ 已启用，`sessions_spawn(runtime="acp")` 可用 |
| /cc 零 LLM 转发 | ❌ 不可行，已搁置（hook 不支持 reply） |
| 管理平台容器（`sandbox-admin`） | 📐 定位明确：web service，承载用户体系、系统配置、session 管理、webhook、定时任务 |
| GitHub webhook 自动触发 | ❓ 待实现——可走 cron 或 hook |
| Prompt 模板 | ❓ 待设计 |
| /cc Tool 方案（每次 ~100 token 路由） | 💡 可作为 /cc 前缀的轻量路由方案，用 ACP runtime 替代原始 acpx 手动调用 |
