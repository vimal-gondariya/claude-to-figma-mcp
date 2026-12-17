# Claude to Figma MCP — one-command installer (Windows PowerShell)
#
#   irm https://raw.githubusercontent.com/wrteam-vimal/claude-to-figma-mcp/main/install.ps1 | iex
#
# Uninstall:
#   $env:CTF_UNINSTALL=1; irm https://raw.githubusercontent.com/wrteam-vimal/claude-to-figma-mcp/main/install.ps1 | iex

$ErrorActionPreference = "Stop"
$Repo   = "wrteam-vimal/claude-to-figma-mcp"
$Branch = "main"
$Dir    = if ($env:CLAUDE_TO_FIGMA_DIR) { $env:CLAUDE_TO_FIGMA_DIR } else { Join-Path $HOME ".claude-to-figma-mcp" }
$Name   = "TalkToFigma"
$CursorCfg = Join-Path $HOME ".cursor\mcp.json"

function Ok($m)   { Write-Host "  [ok] $m" -ForegroundColor Green }
function Warn($m) { Write-Host "  [!]  $m" -ForegroundColor Yellow }

function Set-CursorConfig($action, $nodeBin, $server) {
  if (-not (Test-Path (Join-Path $HOME ".cursor"))) { return }
  if (-not (Get-Command node -ErrorAction SilentlyContinue)) { return }
  # Use Node for JSON merging (works on Windows PowerShell 5.1 and PowerShell 7).
  $js = "const fs=require('fs');const [a,c,n,b,s]=process.argv.slice(1);let j={};try{j=JSON.parse(fs.readFileSync(c,'utf8'))}catch{}j.mcpServers=j.mcpServers||{};if(a==='add')j.mcpServers[n]={command:b,args:[s]};else delete j.mcpServers[n];fs.writeFileSync(c,JSON.stringify(j,null,2)+'\n')"
  node -e $js $action $CursorCfg $Name $nodeBin $server
}

if ($env:CTF_UNINSTALL) {
  Write-Host "Uninstalling Claude to Figma MCP"
  if (Get-Command claude -ErrorAction SilentlyContinue) { claude mcp remove $Name -s user 2>$null | Out-Null; Ok "Removed from Claude Code" }
  Set-CursorConfig "remove" "" ""
  if (Test-Path $Dir) { Remove-Item -Recurse -Force $Dir; Ok "Deleted $Dir" }
  Remove-Item Env:\CTF_UNINSTALL
  Write-Host "  In Figma: Plugins > Development > Manage plugins in development > remove 'Claude to Figma MCP'."
  return
}

Write-Host "Installing Claude to Figma MCP"

# 1. Node.js 18+
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) {
  if (Get-Command winget -ErrorAction SilentlyContinue) {
    Warn "Node.js not found, installing with winget..."
    winget install -e --id OpenJS.NodeJS.LTS --accept-source-agreements --accept-package-agreements
    $env:Path = [Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [Environment]::GetEnvironmentVariable("Path","User")
    $node = Get-Command node -ErrorAction SilentlyContinue
  }
  if (-not $node) { throw "Node.js 18+ is required. Install it from https://nodejs.org (LTS), then run this again." }
}
$NodeBin = $node.Source
$major = [int](& $NodeBin -p "process.versions.node.split('.')[0]")
if ($major -lt 18) { throw "Node.js $(& $NodeBin -v) is too old. Need 18+." }
Ok "Node.js $(& $NodeBin -v) at $NodeBin"

# 2. Get the code
if ((Test-Path (Join-Path $Dir ".git")) -and (Get-Command git -ErrorAction SilentlyContinue)) {
  git -C $Dir pull --ff-only --quiet; Ok "Updated $Dir"
} elseif (Get-Command git -ErrorAction SilentlyContinue) {
  if (Test-Path $Dir) { Remove-Item -Recurse -Force $Dir }
  git clone --quiet --depth 1 -b $Branch "https://github.com/$Repo.git" $Dir; Ok "Cloned to $Dir"
} else {
  if (Test-Path $Dir) { Remove-Item -Recurse -Force $Dir }
  $zip = Join-Path $env:TEMP "claude-to-figma-mcp.zip"
  $tmp = Join-Path $env:TEMP "claude-to-figma-mcp-extract"
  Invoke-WebRequest "https://codeload.github.com/$Repo/zip/refs/heads/$Branch" -OutFile $zip
  if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
  Expand-Archive $zip -DestinationPath $tmp
  Move-Item (Get-ChildItem $tmp | Select-Object -First 1).FullName $Dir
  Remove-Item $zip; Remove-Item -Recurse -Force $tmp
  Ok "Downloaded to $Dir (git not found, used zip)"
}
$Server   = Join-Path $Dir "dist\server.cjs"
$Manifest = Join-Path $Dir "figma-plugin\manifest.json"
if (-not (Test-Path $Server)) { throw "dist\server.cjs missing in $Dir" }

# 3. Register MCP server
$registered = $false
if (Get-Command claude -ErrorAction SilentlyContinue) {
  claude mcp remove $Name -s user 2>$null | Out-Null
  claude mcp add -s user $Name -- $NodeBin $Server | Out-Null
  Ok "Registered '$Name' in Claude Code (all projects)"; $registered = $true
}
if (Test-Path (Join-Path $HOME ".cursor")) {
  Set-CursorConfig "add" $NodeBin $Server; Ok "Registered '$Name' in Cursor ($CursorCfg)"; $registered = $true
}
if (-not $registered) {
  Warn "Claude Code CLI not found. Add this MCP server manually: command=$NodeBin args=$Server"
}

Set-Clipboard -Value $Manifest -ErrorAction SilentlyContinue
Write-Host ""
Write-Host "Done. 3 steps left:"
Write-Host "  1. Restart Claude Code / Cursor (the relay starts automatically)."
Write-Host "  2. Figma DESKTOP app > Ctrl+K > 'Import plugin from manifest' > pick (copied to clipboard):"
Write-Host "       $Manifest"
Write-Host "  3. Plugins > Development > Claude to Figma MCP > Connect, then tell Claude:"
Write-Host "       'Join Talk to Figma channel <CHANNEL_ID> and ...'"
