# Agent Access Methods & Support Matrix

English | [中文](zh/agent-access.md)

> Compiled 2026-07-03. Coding agents and protocols evolve fast — this may be outdated; verify key cells before relying on it.

## Background

`agent-sandbox` container names follow `<family>-<runtime>-<protocol>` (see [conventions.md](conventions.md)), where `protocol` is the **access-method suffix**. This doc locks in **three access methods** as naming suffixes: **ACP protocol / CLI command / HTTP interface**.

MCP and WebSocket are **not** access-method suffixes:

- **MCP**: most agents are MCP *clients* (they call external tools); few can natively act as an MCP *server* (only Claude Code's `claude mcp serve`). Not a general access method.
- **WebSocket**: it's a transport, not a protocol. ACP's native transport is stdio; remote transports (HTTP/SSE/WebSocket) are in the ACP spec's RFDS draft. The standard answer for multi-turn over WebSocket is ACP, not raw WS.

## 1. The three access methods (common properties)

### ACP protocol
- **Traits**: open standard (JSON-RPC 2.0), decouples client (editor/orchestrator) from agent. Native transport is stdio (agent as subprocess); remote transports (HTTP/SSE/WebSocket) are in draft (RFDS). Built-in multi-turn session semantics (`session/new`, `session/prompt`, resume, session id), tool calls, permissions, cancellation — all standard events. Broadest cross-agent coverage.
- **Fit**: multi-turn agentic sessions; editor integration; orchestrator-driven; session resume / background tracking; standardized agent swap.
- **Cost**: heavier (long-lived server/adapter); ecosystem still alpha, adapter version drift; remote transport not finalized.

### CLI command
- **Traits**: no server. Run the agent's non-interactive/headless mode, feed a prompt or script, capture stdout and exit code, process exits. Usually supports `--json`/stream structured output. Stateless (fresh each run unless session state is mounted).
- **Fit**: one-shot tasks; CI/CD; batch; simple code runners; fire-and-forget; scripted calls.
- **Cost**: no multi-turn session (restart cost each time); no persistent client streaming; parallel tasks ≈ multiple containers; session persistence is your job.

### HTTP interface
- **Traits**: long-lived HTTP server in the container, custom API (REST + SSE streaming). Contract is custom, non-standard (each container's API differs). HTTP middleware is stackable (auth / rate-limit / observability).
- **Fit**: integrating into a web service / control plane; remote HTTP calls; concurrent multi-client; HTTP auth / rate-limiting; long-task streaming.
- **Cost**: non-standard contract (per container); few agents ship a native HTTP server, most need a wrapper; session management is your job.

## 2. Agent support matrix

> Legend: ✅ native · ⚠️ via adapter or community wrapper · ❌ none · ❓ unverified

| Agent | ACP | CLI | HTTP | Traits (beyond the common) |
|---|---|---|---|---|
| Claude Code | ⚠️ `claude-agent-acp` | ✅ `claude -p` / `--output-format` | ❌ | Additionally native `claude mcp serve` (MCP server and client at once); Anthropic-native; most mature tool/permission model |
| Codex CLI | ⚠️ `codex-acp` | ✅ `codex exec` / `--json` | ❌ | Built-in sandbox policy (`read-only`/`workspace-write`/`danger-full-access`); `exec` supports resume; OpenAI-native |
| Gemini CLI | ✅ native `--experimental-acp` | ✅ | ❌ | ⚠️ Retiring 2026-06-18 for free/Pro/Ultra → Antigravity CLI (`agy`); Enterprise/paid-API unaffected |
| Cursor | ✅ native `cursor-agent acp` | ✅ `cursor-agent` | ❌ | IDE-first (Cursor editor); CLI is its headless form |
| GitHub Copilot | ✅ native `copilot --acp --stdio` | ✅ | ❌ | GitHub-native; ACP still public preview |
| OpenCode | ✅ native `opencode acp` | ✅ `opencode run` | ✅ `opencode serve` (OpenAPI+SSE :4096) | HTTP is the internal backbone (TUI is a client of the server); OpenAPI auto-generates SDK; BYOK 75+ providers |
| Goose | ✅ native (ACP server) | ✅ | ⚠️ official "API" mentioned (HTTP server mode not fully verified) | Rust; AAIF/Linux Foundation; can in turn use Claude Code/Codex as ACP providers; deep MCP client (70+ extensions); desktop+CLI+API |
| OpenHands | ❓ (listed in registry, mechanism unconfirmed) | ✅ | ✅ platform runtime HTTP + Python SDK | Platform-type (not a single agent): runtime sandbox + control plane; end-to-end autonomous; on the heavy side |
| Aider | ❌ | ✅ `aider --message` | ❌ | git-centric (works via commits/diffs); mature, no subagents; BYOK; OpenRouter staple |
| Cline | ✅ native `cline --acp` | ✅ headless `-y` / `--json` | ❌ | VS Code roots, CLI 2.0 (Feb 2026) goes terminal-first; Skills/Hooks/MCP; bundled free Kimi K2.5 / Minimax M2.5 |
| Kilo Code | ✅ `@kilocode/cli acp` | ✅ | ❌ | Forked from Cline+Roo; orchestrator mode routes to Architect/Coder/Debugger subagents; 500+ models; MCP marketplace; Memory Bank |
| Roo Code | ❓ | ✅ headless | ❌ | Forked from Cline; custom modes; Roo Cloud; SOC 2 |
| Augment Code (Auggie) | ✅ `auggie --acp` | ✅ | ❌ | Enterprise; codebase context indexing |
| Qwen Code | ✅ `--acp --experimental-skills` | ✅ | ❌ | Alibaba; Qwen models; experimental skills |
| Kimi CLI | ✅ native | ✅ | ❌ | Moonshot; long context |
| Kiro CLI | ✅ native | ✅ | ❌ | AWS family (Kiro) |
| Factory Droid | ✅ native `droid exec --output-format acp` | ✅ `droid exec` | ❌ | Factory; ACP is one of its exec output formats |
| Amazon Q Developer CLI | ❓ (no ACP seen) | ✅ | ❌ | AWS-native (Lambda/ECS/DynamoDB/CloudFormation); Java upgrade transformation agent; security scanning |
| Sourcegraph Cody | ❓ | ✅ (has CLI) | ❌ | Multi-repo code-graph retrieval; more assistant than autonomous agent; enterprise |
| Devin | ❓ | ❓ | ✅ (cloud HTTP API) | Closed-source cloud (Cognition); can't self-host in a container; end-to-end autonomous SWE |

**Not listed individually** (in the ACP registry; basically "standard ACP+CLI, no special traits"): Pi (`pi-acp` adapter), Docker cagent, Qoder CLI, Mistral Vibe (Devstral), Junie (JetBrains), Hermes, fast-agent, etc. — nothing notable beyond the common properties.

### Cross-cutting observations

- **Claude Code has the fullest access coverage** (ACP via adapter, CLI, plus native MCP-server; only native HTTP missing).
- **OpenCode / Goose are the multi-protocol templates**: OpenCode is dual-native ACP+HTTP; Goose is native ACP + has an API + can drive other agents.
- **The `-http` native club is the smallest**: OpenCode / Goose / OpenHands / Devin; everyone else needs a custom wrapper for `-http`.
- **Aider is the "CLI-only" representative**: no ACP, no HTTP — only `-cli` fits.

## 3. Sources

- ACP adapter table: https://github.com/openclaw/acpx
- ACP agent registry: https://agentclientprotocol.com/get-started/agents
- ACP spec: https://agentclientprotocol.com
- ACP remote transport RFDS (HTTP/SSE/WebSocket): https://agentclientprotocol.com/rfds/streamable-http-websocket-transport
- ACP introduction (marcnuri): https://blog.marcnuri.com/agent-client-protocol-acp-introduction
- OpenCode ACP: https://opencode.ai/docs/acp
- OpenCode Server (HTTP): https://opencode.ai/docs/server
- Codex non-interactive: https://developers.openai.com/codex/noninteractive
- Codex CLI reference: https://developers.openai.com/codex/cli/reference
- Claude Code headless: https://institute.sfeir.com/en/claude-code/claude-code-headless-mode-and-ci-cd/command-reference
- Claude Code as MCP Server: https://www.ksred.com/claude-code-as-an-mcp-server-an-interesting-capability-worth-understanding
- Goose docs: https://goose-docs.ai
- OpenHands: https://www.openhands.dev
- Cline CLI 2.0: https://testingcatalog.com/cline-drops-cli-2-0-coding-agent-powered-by-k2-5-and-m2-5-for-free
- MCP spec (transports): https://modelcontextprotocol.io/specification/2025-06-18/basic/transports
