#!/usr/bin/env node
// Claude to Figma MCP — cross-platform setup (Windows, macOS, Linux).
// Registers / unregisters the TalkToFigma MCP server in every AI tool it finds.
//
//   node scripts/setup.cjs            install (register in detected tools)
//   node scripts/setup.cjs uninstall  remove from all tools
//   node scripts/setup.cjs print      only print config for manual setup
//
// Uses only Node built-ins. Never overwrites a config file it cannot parse; backs up before writing.
"use strict";
const fs = require("fs");
const os = require("os");
const path = require("path");
const { spawnSync } = require("child_process");

const NAME = "TalkToFigma";
const ROOT = path.resolve(__dirname, "..");
const SERVER = path.join(ROOT, "dist", "server.cjs");
const MANIFEST = path.join(ROOT, "figma-plugin", "manifest.json");
const IS_WIN = process.platform === "win32";
const IS_MAC = process.platform === "darwin";
// Prefer a stable node path (e.g. /opt/homebrew/bin/node, not a versioned Cellar path that
// breaks on upgrade). The installers pass the one they chose in CTF_NODE.
const NODE = process.env.CTF_NODE || stableNode() || process.execPath;
const HOME = os.homedir();
const IS_WSL = process.platform === "linux" && /microsoft/i.test(os.release());
const action = (process.argv[2] || "install").toLowerCase();

const useColor = process.stdout.isTTY && !process.env.NO_COLOR;
const color = (c, s) => (useColor ? `\x1b[${c}m${s}\x1b[0m` : s);
const ok = (m) => console.log(`  ${color(32, "[ok]")} ${m}`);
const warn = (m) => console.log(`  ${color(33, "[!] ")} ${m}`);
const bold = (m) => console.log(color(1, m));

// ---------- helpers ----------
function which(cmd) {
  const r = IS_WIN
    ? spawnSync("where", [cmd], { encoding: "utf8" })
    : spawnSync("sh", ["-c", 'command -v "$1"', "sh", cmd], { encoding: "utf8" });
  return r.status === 0 && r.stdout.trim() ? r.stdout.trim().split(/\r?\n/)[0] : null;
}

function run(cmd, args) {
  const opts = { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] };
  if (IS_WIN) {
    // CLIs on Windows are often .cmd shims, which need a shell; quote args for cmd.exe.
    const q = (a) => (/[\s"&|<>^()]/.test(a) ? `"${a.replace(/"/g, '""')}"` : a);
    return spawnSync([cmd, ...args].map(q).join(" "), { ...opts, shell: true });
  }
  return spawnSync(cmd, args, opts);
}

function stableNode() {
  const p = which("node");
  if (!p) return null;
  try {
    // Same binary as the one running us (resolving symlinks)? Then the PATH form is safe.
    return fs.realpathSync(p) === fs.realpathSync(process.execPath) ? p : null;
  } catch {
    return null;
  }
}

function appData() {
  if (IS_WIN) return process.env.APPDATA || path.join(HOME, "AppData", "Roaming");
  if (IS_MAC) return path.join(HOME, "Library", "Application Support");
  return process.env.XDG_CONFIG_HOME || path.join(HOME, ".config");
}

// Edit a JSON config file in place. Skips (never clobbers) files with comments / invalid JSON.
function editJson(file, mutate) {
  let data = {};
  if (fs.existsSync(file)) {
    const raw = fs.readFileSync(file, "utf8").replace(/^﻿/, "");
    if (raw.trim()) {
      try {
        data = JSON.parse(raw);
      } catch {
        return `skipped, ${file} has comments or invalid JSON, so it was not touched. Edit "${NAME}" there by hand.`;
      }
    }
  }
  if (mutate(data) === false) return null;
  if (fs.existsSync(file)) fs.copyFileSync(file, file + ".bak");
  else fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, JSON.stringify(data, null, 2) + "\n");
  return null;
}

const stdioEntry = () => ({ command: NODE, args: [SERVER] });

function jsonClient(name, dir, file, key = "mcpServers", entry = stdioEntry) {
  return {
    name,
    file: () => file(dir()),
    detect: () => fs.existsSync(dir()),
    add: () =>
      editJson(file(dir()), (j) => {
        j[key] = j[key] || {};
        j[key][NAME] = entry();
      }),
    remove: () =>
      fs.existsSync(file(dir()))
        ? editJson(file(dir()), (j) => {
            if (!j[key] || !j[key][NAME]) return false;
            delete j[key][NAME];
          })
        : null,
  };
}

function cliClient(name, bin, addArgs, removeArgs) {
  return {
    name,
    detect: () => !!which(bin),
    add() {
      run(bin, removeArgs);
      const r = run(bin, addArgs);
      return r.status === 0 ? null : (r.stderr || r.stdout || `${bin} failed`).trim();
    },
    remove() {
      run(bin, removeArgs);
      return null;
    },
  };
}

// ---------- supported AI tools ----------
const clients = [
  cliClient("Claude Code", "claude", ["mcp", "add", "-s", "user", NAME, "--", NODE, SERVER], ["mcp", "remove", NAME, "-s", "user"]),
  cliClient("Codex CLI", "codex", ["mcp", "add", NAME, "--", NODE, SERVER], ["mcp", "remove", NAME]),
  jsonClient("Cursor", () => path.join(HOME, ".cursor"), (d) => path.join(d, "mcp.json")),
  jsonClient("Gemini CLI", () => path.join(HOME, ".gemini"), (d) => path.join(d, "settings.json")),
  jsonClient("Windsurf", () => path.join(HOME, ".codeium", "windsurf"), (d) => path.join(d, "mcp_config.json")),
  jsonClient("Claude Desktop", () => path.join(appData(), "Claude"), (d) => path.join(d, "claude_desktop_config.json")),
  jsonClient(
    "VS Code (Copilot agent mode)",
    () => path.join(appData(), "Code", "User"),
    (d) => path.join(d, "mcp.json"),
    "servers",
    () => ({ type: "stdio", ...stdioEntry() })
  ),
];

function copyToClipboard(text) {
  const tries = IS_WIN
    ? [["clip", []]]
    : IS_MAC
      ? [["pbcopy", []]]
      : [["wl-copy", []], ["xclip", ["-selection", "clipboard"]], ["xsel", ["--clipboard", "--input"]], ["clip.exe", []]];
  for (const [cmd, args] of tries) {
    if (!which(cmd)) continue;
    try {
      if (spawnSync(cmd, args, { input: text, shell: IS_WIN, timeout: 3000 }).status === 0) return true;
    } catch {}
  }
  return false;
}

function printManual() {
  console.log(`\n  Any other MCP client: add a stdio server named "${NAME}":`);
  console.log(JSON.stringify({ mcpServers: { [NAME]: stdioEntry() } }, null, 2).replace(/^/gm, "    "));
}

// ---------- main ----------
if (!fs.existsSync(SERVER)) {
  console.error(`dist/server.cjs not found in ${ROOT}`);
  process.exit(1);
}

if (action === "print") {
  printManual();
  process.exit(0);
}

if (action === "uninstall") {
  for (const c of clients) {
    if (!c.detect()) continue;
    const err = c.remove();
    err ? warn(`${c.name}: ${err}`) : ok(`Removed from ${c.name}`);
  }
  process.exit(0);
}

let count = 0;
for (const c of clients) {
  if (!c.detect()) continue;
  const err = c.add();
  if (err) warn(`${c.name}: ${err}`);
  else {
    ok(`Registered "${NAME}" in ${c.name}${c.file ? ` (${c.file()})` : ""}`);
    count++;
  }
}
if (count === 0) warn("No supported AI tool detected. Use the config below in your tool.");
printManual();

// Under WSL, Figma (a Windows app) needs the Windows form of the path.
const manifestShown = IS_WSL
  ? (spawnSync("wslpath", ["-w", MANIFEST], { encoding: "utf8" }).stdout || MANIFEST).trim()
  : MANIFEST;
const copied = copyToClipboard(manifestShown) ? " (copied to clipboard)" : "";
const key = IS_MAC ? "Cmd" : "Ctrl";
console.log("");
bold("Done. 3 steps left:");
console.log("  1. Restart your AI tool. The relay starts automatically with the MCP server.");
console.log(`  2. Figma DESKTOP app > ${key}+K > "Import plugin from manifest" > pick:`);
console.log(`       ${manifestShown}${copied}`);
if (IS_WSL) {
  console.log("     WSL: if the plugin cannot connect, set CTF_RELAY_HOST=0.0.0.0 for the MCP server (see README).");
}
if (IS_MAC) console.log("     (file picker: Cmd+Shift+G, paste the path)");
if (IS_WIN) console.log("     (file picker: paste the path into the File name box)");
console.log("  3. Plugins > Development > Claude to Figma MCP > Connect, then tell your AI:");
console.log('       "Join Talk to Figma channel <CHANNEL_ID> and ..."');
