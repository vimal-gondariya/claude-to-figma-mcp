#!/usr/bin/env bash
# Claude to Figma MCP — one-command installer (macOS / Linux)
#
#   curl -fsSL https://raw.githubusercontent.com/wrteam-vimal/claude-to-figma-mcp/main/install.sh | bash
#
# What it does (nothing else):
#   1. Puts this repo in ~/.claude-to-figma-mcp (git clone, or tarball if git is missing)
#   2. Registers the "TalkToFigma" MCP server with Claude Code (user scope) and Cursor (if installed)
#   3. Prints the Figma plugin manifest path to import
# Needs only Node.js 18+. No npm install, no Bun, no build step: dist/server.cjs is prebuilt.
#
# Uninstall:  curl -fsSL https://raw.githubusercontent.com/wrteam-vimal/claude-to-figma-mcp/main/install.sh | bash -s -- --uninstall

set -euo pipefail

REPO="wrteam-vimal/claude-to-figma-mcp"
BRANCH="main"
DIR="${CLAUDE_TO_FIGMA_DIR:-$HOME/.claude-to-figma-mcp}"
NAME="TalkToFigma"

bold() { printf '\033[1m%s\033[0m\n' "$*"; }
ok()   { printf '  \033[32m✓\033[0m %s\n' "$*"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }
die()  { printf '  \033[31m✗\033[0m %s\n' "$*" >&2; exit 1; }

cursor_config() { # $1 = add|remove
  local cfg="$HOME/.cursor/mcp.json"
  [ -d "$HOME/.cursor" ] || return 0
  node - "$1" "$cfg" "$NAME" "$NODE_BIN" "$DIR/dist/server.cjs" <<'JS'
const fs = require('fs');
const [action, cfg, name, nodeBin, server] = process.argv.slice(2);
let j = {};
try { j = JSON.parse(fs.readFileSync(cfg, 'utf8')); } catch {}
j.mcpServers = j.mcpServers || {};
if (action === 'add') j.mcpServers[name] = { command: nodeBin, args: [server] };
else delete j.mcpServers[name];
fs.writeFileSync(cfg, JSON.stringify(j, null, 2) + '\n');
JS
}

# ---------- uninstall ----------
if [ "${1:-}" = "--uninstall" ]; then
  bold "Uninstalling Claude to Figma MCP"
  NODE_BIN="$(command -v node || echo node)"
  if command -v claude >/dev/null 2>&1; then
    claude mcp remove "$NAME" -s user >/dev/null 2>&1 && ok "Removed from Claude Code" || warn "Not registered in Claude Code"
  fi
  command -v node >/dev/null 2>&1 && cursor_config remove && [ -d "$HOME/.cursor" ] && ok "Removed from Cursor"
  rm -rf "$DIR" && ok "Deleted $DIR"
  echo "  In Figma: Plugins → Development → Manage plugins in development → remove \"Claude to Figma MCP\"."
  exit 0
fi

bold "Installing Claude to Figma MCP"

# ---------- 1. Node.js 18+ ----------
if ! command -v node >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    warn "Node.js not found, installing with Homebrew…"
    brew install node
  else
    die "Node.js 18+ is required. Install it from https://nodejs.org (LTS), then run this again."
  fi
fi
NODE_BIN="$(command -v node)"
NODE_MAJOR="$("$NODE_BIN" -p 'process.versions.node.split(".")[0]')"
[ "$NODE_MAJOR" -ge 18 ] || die "Node.js $("$NODE_BIN" -v) is too old. Need 18 or newer: https://nodejs.org"
ok "Node.js $("$NODE_BIN" -v) at $NODE_BIN"

# ---------- 2. Get the code ----------
if [ -d "$DIR/.git" ] && command -v git >/dev/null 2>&1; then
  git -C "$DIR" pull --ff-only --quiet && ok "Updated $DIR"
elif command -v git >/dev/null 2>&1 && git --version >/dev/null 2>&1; then
  rm -rf "$DIR"
  git clone --quiet --depth 1 -b "$BRANCH" "https://github.com/$REPO.git" "$DIR" && ok "Cloned to $DIR"
else
  rm -rf "$DIR"; mkdir -p "$DIR"
  curl -fsSL "https://codeload.github.com/$REPO/tar.gz/refs/heads/$BRANCH" | tar -xz -C "$DIR" --strip-components=1
  ok "Downloaded to $DIR (git not found, used tarball)"
fi
[ -f "$DIR/dist/server.cjs" ] || die "dist/server.cjs missing in $DIR"
MANIFEST="$DIR/figma-plugin/manifest.json"

# ---------- 3. Register MCP server ----------
REGISTERED=0
if command -v claude >/dev/null 2>&1; then
  claude mcp remove "$NAME" -s user >/dev/null 2>&1 || true
  claude mcp add -s user "$NAME" -- "$NODE_BIN" "$DIR/dist/server.cjs" >/dev/null
  ok "Registered \"$NAME\" in Claude Code (all projects)"
  REGISTERED=1
fi
if [ -d "$HOME/.cursor" ]; then
  cursor_config add && ok "Registered \"$NAME\" in Cursor (~/.cursor/mcp.json)"
  REGISTERED=1
fi
if [ "$REGISTERED" = 0 ]; then
  warn "Claude Code CLI not found. Add this MCP server to your AI tool manually:"
  echo "      command: $NODE_BIN"
  echo "      args:    $DIR/dist/server.cjs"
fi

# ---------- 4. Next steps ----------
command -v pbcopy >/dev/null 2>&1 && printf '%s' "$MANIFEST" | pbcopy && COPIED=" (copied to clipboard)" || COPIED=""
echo
bold "Done. 3 steps left:"
echo "  1. Restart Claude Code / Cursor (the relay now starts automatically with the MCP server)."
echo "  2. Figma DESKTOP app → Cmd/Ctrl+K → \"Import plugin from manifest\" → pick:"
echo "       $MANIFEST$COPIED"
echo "     (macOS file picker: Cmd+Shift+G, paste the path)"
echo "  3. Plugins → Development → Claude to Figma MCP → Connect, then tell Claude:"
echo "       \"Join Talk to Figma channel <CHANNEL_ID> and …\""
