#!/usr/bin/env node
/**
 * acp-server.mjs — Container-side ACP WebSocket bridge
 *
 * Listens on ws://0.0.0.0:8080/acp
 * For each WebSocket connection, spawns a claude-agent-acp child process
 * and bridges NDJSON between WebSocket and the child's stdin/stdout.
 *
 * Health check: GET http://0.0.0.0:8080/health
 */

import { createServer } from "node:http";
import { WebSocketServer } from "ws";
import { spawn } from "node:child_process";

const PORT = parseInt(process.env.ACP_PORT || "8080", 10);
const CLAUDE_AGENT_CMD = process.env.CLAUDE_AGENT_CMD || "claude-agent-acp";
const MAX_CONNECTIONS = parseInt(process.env.ACP_MAX_CONNECTIONS || "8", 10);

let activeConnections = 0;

const httpServer = createServer((req, res) => {
  if (req.url === "/health") {
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(JSON.stringify({
      status: "ok",
      uptime: Math.floor(process.uptime()),
      activeConnections,
      maxConnections: MAX_CONNECTIONS,
    }));
    return;
  }
  res.writeHead(404, { "Content-Type": "text/plain" });
  res.end("Not Found");
});

const wss = new WebSocketServer({ noServer: true });

httpServer.on("upgrade", (req, socket, head) => {
  const url = new URL(req.url || "/", `http://${req.headers.host}`);
  if (url.pathname !== "/acp") {
    socket.destroy();
    return;
  }
  if (activeConnections >= MAX_CONNECTIONS) {
    socket.write("HTTP/1.1 503 Service Unavailable\r\n\r\n");
    socket.destroy();
    return;
  }
  wss.handleUpgrade(req, socket, head, (ws) => {
    wss.emit("connection", ws, req);
  });
});

wss.on("connection", (ws) => {
  activeConnections++;
  const connId = `${Date.now()}-${activeConnections}`;
  console.error(`[acp-server] connection ${connId} opened (${activeConnections} active)`);

  const child = spawn(CLAUDE_AGENT_CMD, [], {
    stdio: ["pipe", "pipe", "pipe"],
    env: { ...process.env },
  });

  let childAlive = true;
  let wsAlive = true;

  // WS → child.stdin (raw byte pipe)
  ws.on("message", (data, isBinary) => {
    if (!childAlive) return;
    const buf = isBinary ? data : Buffer.from(data);
    if (!child.stdin.write(buf)) {
      ws.pause();
      child.stdin.once("drain", () => {
        if (wsAlive) ws.resume();
      });
    }
  });

  // child.stdout → WS (raw byte pipe)
  child.stdout.on("data", (chunk) => {
    if (wsAlive && ws.readyState === ws.OPEN) {
      ws.send(chunk);
    }
  });

  // child.stderr → log
  child.stderr.on("data", (chunk) => {
    const lines = chunk.toString("utf-8").trim().split("\n");
    for (const line of lines) {
      if (line) console.error(`[claude-agent-acp] ${line}`);
    }
  });

  // Cleanup
  function cleanup(reason) {
    if (!childAlive && !wsAlive) return;
    console.error(`[acp-server] connection ${connId} closing: ${reason}`);
    if (childAlive) {
      childAlive = false;
      try { child.kill("SIGTERM"); } catch {}
      setTimeout(() => {
        try { child.kill("SIGKILL"); } catch {}
      }, 3000);
    }
    if (wsAlive) {
      wsAlive = false;
      try { ws.close(); } catch {}
    }
  }

  ws.on("close", () => {
    cleanup("ws closed");
    activeConnections--;
  });
  ws.on("error", (err) => {
    cleanup(`ws error: ${err.message}`);
    activeConnections--;
  });

  child.on("exit", (code, signal) => {
    childAlive = false;
    console.error(`[acp-server] child ${connId} exited code=${code} signal=${signal}`);
    cleanup("child exited");
  });
  child.on("error", (err) => {
    childAlive = false;
    console.error(`[acp-server] child ${connId} error: ${err.message}`);
    cleanup("child error");
    activeConnections--;
  });
});

httpServer.listen(PORT, "0.0.0.0", () => {
  console.log(`[acp-server] listening on http://0.0.0.0:${PORT}`);
  console.log(`[acp-server] WebSocket endpoint: ws://0.0.0.0:${PORT}/acp`);
  console.log(`[acp-server] Health: http://0.0.0.0:${PORT}/health`);
  console.log(`[acp-server] Agent command: ${CLAUDE_AGENT_CMD}`);
  console.log(`[acp-server] Max connections: ${MAX_CONNECTIONS}`);
});

// Graceful shutdown
function shutdown(signal) {
  console.log(`[acp-server] ${signal} received, shutting down...`);
  wss.clients.forEach((ws) => {
    try { ws.close(1001, "server shutting down"); } catch {}
  });
  setTimeout(() => {
    httpServer.close();
    process.exit(0);
  }, 2000);
}

process.on("SIGTERM", () => shutdown("SIGTERM"));
process.on("SIGINT", () => shutdown("SIGINT"));
