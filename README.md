# Claude to Figma MCP

Let **Claude Code** (or Cursor) read and edit your open Figma file — rename layers, change text and colors,
build frames, export images — through a local Figma plugin, using **your own Figma permissions**.

- **One command install.** Only needs Node.js 18+. No `npm install`, no Bun, no build step, no second terminal.
- **Relay built in.** The WebSocket relay starts automatically with the MCP server (localhost only).
- **No Figma MCP quota.** Does not use Figma's official MCP server or REST API, so plan call limits do not apply.
- **No analytics.** The plugin's usage tracking is removed; nothing leaves your machine.

![How it works](docs/screenshots/00-architecture.svg)

> Works with the **Figma desktop app** only. Figma in a browser cannot run development plugins.

---

## Quick start (3 minutes)

### 1. Install: one line

**macOS / Linux** (Terminal):

```bash
curl -fsSL https://raw.githubusercontent.com/wrteam-vimal/claude-to-figma-mcp/main/install.sh | bash
```

**Windows** (PowerShell):

```powershell
irm https://raw.githubusercontent.com/wrteam-vimal/claude-to-figma-mcp/main/install.ps1 | iex
```

**Or let Claude install it.** Paste this into Claude Code:

```text
Install the Figma MCP from https://github.com/wrteam-vimal/claude-to-figma-mcp — follow its README "For AI agents" section.
```

The installer:
1. downloads this repo to `~/.claude-to-figma-mcp` (with git, or a zip if git is missing);
2. registers the MCP server **TalkToFigma** in Claude Code (all projects) and in Cursor (if installed);
3. prints the plugin path and copies it to your clipboard.

![Install in terminal](docs/screenshots/01-install-terminal.svg)

Then **restart Claude Code / Cursor** so the new tools load. Check with `claude mcp list`: you should see
`TalkToFigma: ... ✓ Connected`.

### 2. Import the Figma plugin (one time)

1. Open the **Figma desktop app** and open your design file.
2. Press **Cmd + K** (Windows: **Ctrl + K**) → type **Import plugin from manifest** → Enter.
3. Pick this file (macOS: press **Cmd + Shift + G** and paste the path; it is already on your clipboard):

   ```
   ~/.claude-to-figma-mcp/figma-plugin/manifest.json
   ```
   Windows: `%USERPROFILE%\.claude-to-figma-mcp\figma-plugin\manifest.json`

![Import plugin from manifest](docs/screenshots/02-import-plugin.svg)

### 3. Connect

1. In Figma: **Plugins → Development → Claude to Figma MCP**.
2. Click **Connect**. The plugin shows a **channel ID**, for example `k3x9qv2m`.
3. Keep the plugin window open while Claude works.

![Plugin connected with channel ID](docs/screenshots/03-plugin-connect.svg)

### 4. Talk to Figma

In Claude Code, give the channel ID and say what you want:

```text
Join Talk to Figma channel k3x9qv2m, then rename the selected frame to "Home" and change its fill to #F5F5F5
```

![Claude Code using the Figma tools](docs/screenshots/04-claude-prompt.svg)

---

## Working with screenshots

**Show Claude a screenshot → build it in Figma**

1. Take a screenshot (macOS: **Cmd + Shift + 4**; Windows: **Win + Shift + S**).
2. In Claude Code, paste it with **Ctrl + V** (on macOS too) or drag the image file into the terminal,
   or give its path: `look at ~/Desktop/screen.png`.
3. Ask: *"Join channel k3x9qv2m and recreate this screen as a new frame in Figma, 390×844, using auto layout."*

**Let Claude see what it built.** Ask *"export the frame as PNG and check it against my screenshot"*.
Claude calls `export_node_as_image`, looks at the result, and fixes differences.

**Put an image into a design.** Ask *"set the image fill of the selected rectangle to ~/Desktop/photo.jpg"*
(`set_image_fill`, local file, under ~9 MB).

**Share a screenshot when asking for help** (bug report or issue): capture the plugin window (status and
channel visible) plus the Claude Code error, and attach both. See
[docs/screenshots/README.md](docs/screenshots/README.md) for what to capture.

---

## Example prompts

```text
Join channel k3x9qv2m and list all text layers on the current page.
Change every "Buy now" button label to "Add to cart".
Create a 1440×900 frame called "Landing" with a vertical auto layout, 24 px padding and 16 px gap.
Read the selected component and write the matching React + Tailwind code.
Export the selected frame as PNG to ~/Desktop/home.png.
```

## Available tools (44)

Reading: `get_document_info`, `get_selection`, `read_my_design`, `get_node_info`, `get_nodes_info`,
`scan_text_nodes`, `scan_nodes_by_types`, `get_styles`, `get_local_components`, `get_annotations`,
`get_reactions`, `get_instance_overrides`, `export_node_as_image`

Editing: `create_frame`, `create_rectangle`, `create_text`, `create_component_instance`, `clone_node`,
`move_node`, `resize_node`, `delete_node`, `delete_multiple_nodes`, `set_text_content`,
`set_multiple_text_contents`, `set_fill_color`, `set_stroke_color`, `set_corner_radius`,
`set_image_fill`, `set_layout_mode`, `set_padding`, `set_axis_align`, `set_layout_sizing`,
`set_item_spacing`, `set_annotation`, `set_multiple_annotations`, `set_instance_overrides`,
`set_default_connector`, `create_connections`, `create_section`, `rename_node`, `set_parent`,
`set_focus`, `set_selections`, and `join_channel` (always first).

Run `claude mcp get TalkToFigma` or ask Claude *"list the TalkToFigma tools"* for the full list.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| No **Development** menu in Plugins | You are in Figma in a browser. Use **menu → Open in desktop app**. |
| Plugin: "cannot connect" / not connected | Claude Code is not running, or was started before install. Restart Claude Code, then click **Connect** again. Check `claude mcp list` shows `TalkToFigma ✓ Connected`. |
| Want the relay without Claude running | `node ~/.claude-to-figma-mcp/dist/server.cjs --relay-only` |
| "An error occurred while loading the plugin environment" | The manifest was moved away from `code.js`/`ui.html`. Remove the plugin (**Plugins → Development → Manage plugins in development**) and re-import from `~/.claude-to-figma-mcp/figma-plugin/manifest.json`. |
| Claude says "Must join a channel" | Give it the channel ID shown in the plugin. |
| Commands time out | Plugin window closed or Figma slept. Run the plugin again, **Connect**, share the **new** channel ID. On very large frames, ask about smaller child nodes. |
| `set_image_fill` fails "too large" | Image over ~9 MB; compress it first. |
| TalkToFigma tools not visible | Restart Claude Code. If still missing, run the installer again. |
| `node: command not found` | Install Node.js LTS from [nodejs.org](https://nodejs.org) and run the installer again. |
| Port 3055 already in use | An old relay is running (e.g. `bun run socket` from upstream). That is fine, it is reused. To free it: `lsof -iTCP:3055 -sTCP:LISTEN` and stop that process. |

## Update

Run the same install command again. It pulls the latest version and re-registers.

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/wrteam-vimal/claude-to-figma-mcp/main/install.sh | bash -s -- --uninstall
```

Windows: `$env:CTF_UNINSTALL=1; irm https://raw.githubusercontent.com/wrteam-vimal/claude-to-figma-mcp/main/install.ps1 | iex`

Then in Figma: **Plugins → Development → Manage plugins in development** → remove **Claude to Figma MCP**.

---

## Manual install (no script)

```bash
git clone --depth 1 https://github.com/wrteam-vimal/claude-to-figma-mcp.git ~/.claude-to-figma-mcp
claude mcp add -s user TalkToFigma -- node ~/.claude-to-figma-mcp/dist/server.cjs
```

**Cursor**: add to `~/.cursor/mcp.json` (use your absolute path):

```json
{
  "mcpServers": {
    "TalkToFigma": {
      "command": "node",
      "args": ["/Users/YOUR_NAME/.claude-to-figma-mcp/dist/server.cjs"]
    }
  }
}
```

**Other MCP clients** (Claude Desktop, Windsurf, VS Code): same `command` + `args` as above.

---

## For AI agents

If a user gives you this repository link and asks you to install it:

1. Check `node -v` is 18 or newer. If Node is missing, tell the user to install Node.js LTS from nodejs.org.
2. macOS/Linux: run
   `curl -fsSL https://raw.githubusercontent.com/wrteam-vimal/claude-to-figma-mcp/main/install.sh | bash`.
   Windows: run
   `irm https://raw.githubusercontent.com/wrteam-vimal/claude-to-figma-mcp/main/install.ps1 | iex` in PowerShell.
3. Verify with `claude mcp list` that `TalkToFigma` is listed.
4. Tell the user: restart Claude Code, then in the **Figma desktop app** import
   `~/.claude-to-figma-mcp/figma-plugin/manifest.json` (Cmd/Ctrl+K → "Import plugin from manifest"),
   run **Plugins → Development → Claude to Figma MCP → Connect**, and share the channel ID.
5. When using the tools, always call `join_channel` with that ID first.

Do not run `npm install` or a build: `dist/server.cjs` is a prebuilt, dependency-free bundle.

---

## How it works

| Part | File | Role |
|---|---|---|
| MCP server | `dist/server.cjs` (source `src/server.ts`) | Talks to Claude over stdio, sends commands over WebSocket |
| Relay | `src/relay.ts` (bundled into the server) | Routes messages by channel on `localhost:3055`; started by the first MCP server that finds the port free |
| Figma plugin | `figma-plugin/` | Runs inside Figma, executes the commands with your permissions |

Security notes: the relay listens on loopback (`127.0.0.1` / `::1`) only. The plugin's network access is
limited to `ws://localhost:3055`. Anyone who can run code on your machine and knows the channel ID can
send commands to the open file, so close the plugin when you are done.

## Develop

```bash
git clone https://github.com/wrteam-vimal/claude-to-figma-mcp.git && cd claude-to-figma-mcp
npm install
npm run build      # rebuilds dist/server.cjs (commit it: users run it directly)
```

Server flags: `--relay-only` (run only the relay), `--no-relay` (use an external relay),
`--server=host` (remote relay over `wss://`).

## Credits and license

Based on [sonnylazuardi/cursor-talk-to-figma-mcp](https://github.com/sonnylazuardi/cursor-talk-to-figma-mcp)
(MIT). Changes in this fork: one-command installers, embedded loopback-only Node relay, single-file
dependency-free bundle, analytics removed, Claude Code-focused docs. MIT license, see [LICENSE](LICENSE).

Not affiliated with Figma or Anthropic.
