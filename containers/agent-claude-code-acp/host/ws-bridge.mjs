#!/usr/bin/env node
/**
 * ws-bridge.mjs — Host-side stdio↔WebSocket bridge for ACP
 *
 * acpx spawns this script as if it were a stdio ACP agent.
 * This script connects to the container's ACP WebSocket server
 * and pipes NDJSON between stdin/stdout and the WebSocket.
 *
 * Usage:
 *   node ws-bridge.mjs
 *
 * Environment:
 *   ACP_WS_URL  — WebSocket URL (default: ws://127.0.0.1:8080/acp)
 */

const WS_URL = process.env.ACP_WS_URL || "ws://127.0.0.1:8080/acp";

// Node 22+ has a built-in WebSocket (global). Fall back to `ws` package if needed.
let WebSocketImpl;
try {
  WebSocketImpl = globalThis.WebSocket;
  if (!WebSocketImpl) throw new Error("not found");
} catch {
  try {
    const ws = await import("ws");
    WebSocketImpl = ws.WebSocket;
  } catch {
    console.error("[ws-bridge] No WebSocket implementation available. Need Node 22+ or ws package.");
    process.exit(1);
  }
}

const ws = new WebSocketImpl(WS_URL);
let stdinBuffer = [];
let wsReady = false;

ws.addEventListener("open", () => {
  wsReady = true;
  // Flush buffered stdin data
  for (const data of stdinBuffer) {
    ws.send(data);
  }
  stdinBuffer = [];
});

ws.addEventListener("message", async (event) => {
  let data;
  if (typeof event.data === "string") {
    data = event.data;
  } else if (event.data instanceof ArrayBuffer) {
    data = Buffer.from(event.data).toString("utf-8");
  } else if (event.data instanceof Blob) {
    data = Buffer.from(await event.data.arrayBuffer()).toString("utf-8");
  } else {
    data = String(event.data);
  }
  process.stdout.write(data);
});

ws.addEventListener("close", () => {
  process.exit(0);
});

ws.addEventListener("error", (event) => {
  const msg = event.message || event.error?.message || "unknown error";
  console.error(`[ws-bridge] WebSocket error: ${msg}`);
  process.exit(1);
});

// stdin → WS (raw byte pipe)
process.stdin.setEncoding("utf-8");
process.stdin.on("data", (chunk) => {
  if (wsReady && ws.readyState === WebSocketImpl.OPEN) {
    ws.send(chunk);
  } else {
    stdinBuffer.push(chunk);
  }
});

process.stdin.on("end", () => {
  if (wsReady && ws.readyState === WebSocketImpl.OPEN) {
    ws.close();
  }
  setTimeout(() => process.exit(0), 1000);
});

// Handle signals
function shutdown(signal) {
  if (wsReady && ws.readyState === WebSocketImpl.OPEN) {
    ws.close();
  }
  setTimeout(() => process.exit(0), 1000);
}

process.on("SIGTERM", () => shutdown("SIGTERM"));
process.on("SIGINT", () => shutdown("SIGINT"));
