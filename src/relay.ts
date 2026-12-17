// Embedded WebSocket relay (Node port of upstream src/socket.ts).
// Lets the MCP server start the relay itself, so users never run a second terminal.
// Binds to loopback only (127.0.0.1 and ::1), never to the network.
import http from "http";
import { WebSocketServer, WebSocket } from "ws";

const log = (msg: string) => process.stderr.write(`[RELAY] ${msg}\n`);

const channels = new Map<string, Set<WebSocket>>();

function send(ws: WebSocket, payload: unknown) {
  if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify(payload));
}

function onConnection(ws: WebSocket) {
  send(ws, { type: "system", message: "Please join a channel to start chatting" });

  ws.on("close", () => {
    channels.forEach((clients, channelName) => {
      if (clients.delete(ws)) {
        clients.forEach((c) =>
          send(c, { type: "system", message: "A user has left the channel", channel: channelName })
        );
        if (clients.size === 0) channels.delete(channelName);
      }
    });
  });

  ws.on("message", (raw) => {
    let data: any;
    try {
      data = JSON.parse(raw.toString());
    } catch {
      return;
    }
    const channelName = data?.channel;

    if (data.type === "join") {
      if (!channelName || typeof channelName !== "string") {
        send(ws, { type: "error", message: "Channel name is required" });
        return;
      }
      if (!channels.has(channelName)) channels.set(channelName, new Set());
      const clients = channels.get(channelName)!;
      clients.add(ws);
      log(`client joined channel "${channelName}" (${clients.size} total)`);
      send(ws, { type: "system", message: `Joined channel: ${channelName}`, channel: channelName });
      send(ws, {
        type: "system",
        message: { id: data.id, result: "Connected to channel: " + channelName },
        channel: channelName,
      });
      clients.forEach((c) => {
        if (c !== ws) send(c, { type: "system", message: "A new user has joined the channel", channel: channelName });
      });
      return;
    }

    if (data.type === "message") {
      if (!channelName || typeof channelName !== "string") {
        send(ws, { type: "error", message: "Channel name is required" });
        return;
      }
      const clients = channels.get(channelName);
      if (!clients || !clients.has(ws)) {
        send(ws, { type: "error", message: "You must join the channel first" });
        return;
      }
      clients.forEach((c) => {
        if (c !== ws) send(c, { type: "broadcast", message: data.message, sender: "peer", channel: channelName });
      });
      return;
    }

    if (data.type === "progress_update") {
      const clients = channelName ? channels.get(channelName) : undefined;
      if (!clients || !clients.has(ws)) return;
      clients.forEach((c) => {
        if (c !== ws) send(c, data);
      });
    }
  });
}

function listen(port: number, host: string): Promise<http.Server> {
  return new Promise((resolve, reject) => {
    const server = http.createServer((_req, res) => {
      res.writeHead(200, { "Access-Control-Allow-Origin": "*", "Content-Type": "text/plain" });
      res.end("WebSocket server running");
    });
    const wss = new WebSocketServer({ server });
    wss.on("connection", onConnection);
    server.once("error", reject);
    server.listen(port, host, () => {
      server.off("error", reject);
      resolve(server);
    });
  });
}

/**
 * Start the relay on loopback. Returns true if this process now hosts it,
 * false if the port is already taken (another session's relay: reuse it).
 */
export async function startRelay(port = 3055): Promise<boolean> {
  // CTF_RELAY_HOST overrides the bind address, e.g. 0.0.0.0 when the MCP server runs
  // inside WSL / a container and Figma runs on the Windows host.
  const customHost = process.env.CTF_RELAY_HOST;
  if (customHost) {
    try {
      await listen(port, customHost);
      log(`WebSocket relay running on ${customHost}:${port}`);
      return true;
    } catch (e: any) {
      if (e?.code !== "EADDRINUSE") log(`could not start on ${customHost}:${port}: ${e?.message ?? e}`);
      return false;
    }
  }
  try {
    await listen(port, "127.0.0.1");
  } catch (e: any) {
    if (e?.code === "EADDRINUSE") return false;
    log(`could not start on 127.0.0.1:${port}: ${e?.message ?? e}`);
    return false;
  }
  // Figma may resolve "localhost" to IPv6; also listen on ::1 when available.
  try {
    await listen(port, "::1");
  } catch {
    /* no IPv6 loopback or already bound: fine */
  }
  log(`WebSocket relay running on localhost:${port}`);
  return true;
}
