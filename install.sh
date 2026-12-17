#!/usr/bin/env bash
# Claude to Figma MCP — one-command installer for macOS and Linux (incl. WSL)
#
#   curl -fsSL https://raw.githubusercontent.com/vimal-gondariya/claude-to-figma-mcp/main/install.sh | bash
#
#   1. Uses your Node.js 18+; if missing, downloads a portable Node LTS to ~/.claude-to-figma-mcp-node
#      (checksum verified, no sudo, nothing installed system-wide)
#   2. Puts this repo in ~/.claude-to-figma-mcp (git clone, or tarball if git is missing)
#   3. Runs scripts/setup.cjs: registers the TalkToFigma MCP server in every AI tool it finds
#      (Claude Code, Codex CLI, Cursor, Gemini CLI, Windsurf, Claude Desktop, VS Code)
#
# Uninstall:
#   curl -fsSL https://raw.githubusercontent.com/vimal-gondariya/claude-to-figma-mcp/main/install.sh | bash -s -- --uninstall

set -euo pipefail

REPO="vimal-gondariya/claude-to-figma-mcp"
BRANCH="${CTF_BRANCH:-main}"
DIR="${CLAUDE_TO_FIGMA_DIR:-$HOME/.claude-to-figma-mcp}"
NODE_DIR="$HOME/.claude-to-figma-mcp-node"
NODE_LTS_LINE="22"

say()  { printf '%s\n' "$*"; }
ok()   { printf '  [ok] %s\n' "$*"; }
die()  { printf '  [x] %s\n' "$*" >&2; exit 1; }

dl() { # url -> stdout
  if command -v curl >/dev/null 2>&1; then curl -fsSL "$1"
  elif command -v wget >/dev/null 2>&1; then wget -qO- "$1"
  else die "Need curl or wget."; fi
}

node_ok() { # path -> true if Node >= 18
  [ -x "$1" ] && [ "$("$1" -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)" -ge 18 ]
}

portable_node() {
  local os arch file sums want got tmp
  case "$(uname -s)" in
    Darwin) os=darwin ;;
    Linux)  os=linux ;;
    *) die "Unsupported OS $(uname -s). On Windows use install.ps1." ;;
  esac
  case "$(uname -m)" in
    x86_64|amd64) arch=x64 ;;
    arm64|aarch64) arch=arm64 ;;
    armv7l) arch=armv7l ;;
    *) die "Unsupported CPU $(uname -m). Install Node.js 18+ yourself: https://nodejs.org" ;;
  esac
  if [ "$os" = linux ] && ldd --version 2>&1 | grep -qi musl; then
    die "Alpine/musl Linux: install Node.js yourself (apk add nodejs), then run this again."
  fi
  say "  Downloading portable Node.js ${NODE_LTS_LINE} LTS (${os}-${arch}) to $NODE_DIR ..."
  sums="$(dl "https://nodejs.org/dist/latest-v${NODE_LTS_LINE}.x/SHASUMS256.txt")"
  file="$(printf '%s\n' "$sums" | awk -v s="-${os}-${arch}.tar.gz" '$2 ~ s"$" {print $2; exit}')"
  want="$(printf '%s\n' "$sums" | awk -v f="$file" '$2 == f {print $1}')"
  [ -n "$file" ] && [ -n "$want" ] || die "Could not find a Node.js build for ${os}-${arch}."
  tmp="$(mktemp -d)"
  dl "https://nodejs.org/dist/latest-v${NODE_LTS_LINE}.x/$file" > "$tmp/$file"
  if command -v sha256sum >/dev/null 2>&1; then got="$(sha256sum "$tmp/$file" | awk '{print $1}')"
  else got="$(shasum -a 256 "$tmp/$file" | awk '{print $1}')"; fi
  [ "$got" = "$want" ] || die "Node.js download checksum mismatch."
  rm -rf "$NODE_DIR"; mkdir -p "$NODE_DIR"
  tar -xzf "$tmp/$file" -C "$NODE_DIR" --strip-components=1
  rm -rf "$tmp"
  NODE_BIN="$NODE_DIR/bin/node"
}

# ---------- find Node 18+ ----------
NODE_BIN=""
if command -v node >/dev/null 2>&1 && node_ok "$(command -v node)"; then
  NODE_BIN="$(command -v node)"
elif node_ok "$NODE_DIR/bin/node"; then
  NODE_BIN="$NODE_DIR/bin/node"
fi

# ---------- uninstall ----------
if [ "${1:-}" = "--uninstall" ]; then
  say "Uninstalling Claude to Figma MCP"
  if [ -n "$NODE_BIN" ] && [ -f "$DIR/scripts/setup.cjs" ]; then
    "$NODE_BIN" "$DIR/scripts/setup.cjs" uninstall
  elif command -v claude >/dev/null 2>&1; then
    claude mcp remove TalkToFigma -s user >/dev/null 2>&1 || true
  fi
  rm -rf "$DIR" && ok "Deleted $DIR"
  [ -d "$NODE_DIR" ] && rm -rf "$NODE_DIR" && ok "Deleted $NODE_DIR"
  say "  In Figma: Plugins > Development > Manage plugins in development > remove \"Claude to Figma MCP\"."
  exit 0
fi

say "Installing Claude to Figma MCP"
[ -n "$NODE_BIN" ] || portable_node
ok "Node.js $("$NODE_BIN" -v) at $NODE_BIN"

# ---------- get the code ----------
if [ -d "$DIR/.git" ] && command -v git >/dev/null 2>&1; then
  git -C "$DIR" fetch --quiet --depth 1 origin "$BRANCH"
  git -C "$DIR" checkout --quiet -B "$BRANCH" FETCH_HEAD
  ok "Updated $DIR"
elif command -v git >/dev/null 2>&1 && git --version >/dev/null 2>&1; then
  rm -rf "$DIR"
  git clone --quiet --depth 1 -b "$BRANCH" "https://github.com/$REPO.git" "$DIR"
  ok "Cloned to $DIR"
else
  rm -rf "$DIR"; mkdir -p "$DIR"
  dl "https://codeload.github.com/$REPO/tar.gz/refs/heads/$BRANCH" | tar -xz -C "$DIR" --strip-components=1
  ok "Downloaded to $DIR (git not found, used tarball)"
fi

# ---------- register in AI tools + next steps (same code on every OS) ----------
CTF_NODE="$NODE_BIN" "$NODE_BIN" "$DIR/scripts/setup.cjs" install
