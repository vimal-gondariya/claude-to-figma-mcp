# Screenshots

The images in the main README are SVG illustrations so they always render on GitHub. To replace one
with a real screen capture, save a PNG here with the same base name and update its link in
`../../README.md` (e.g. `03-plugin-connect.svg` → `03-plugin-connect.png`).

| File | What to capture |
|---|---|
| `00-architecture` | Diagram, keep as is |
| `01-install-terminal` | Terminal after running the one-line installer (green ✓ lines + "Done. 3 steps left") |
| `02-import-plugin` | Figma desktop, Cmd/Ctrl+K open with "Import plugin from manifest" highlighted |
| `03-plugin-connect` | Plugin window after **Connect**, showing "Connected … in channel: XXXXXXXX" |
| `04-claude-prompt` | Claude Code running `join_channel` and an edit tool successfully |

## How to capture

- macOS: **Cmd + Shift + 4**, then **Space** and click a window (window only, clean shadow).
- Windows: **Win + Shift + S** → Window snip.
- Crop to the relevant window, width about 900–1400 px, PNG.
- Hide private things first: file names, team names, emails, client designs.

## Sharing screenshots when you report a problem

Open an issue and attach:

1. The plugin window (status message + channel visible).
2. The Claude Code output with the error (or `claude mcp list` output).
3. Your OS, `node -v`, and the Figma desktop app version (**Help → About Figma**).
