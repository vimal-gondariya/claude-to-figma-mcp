# Claude to Figma MCP — one-command installer for Windows (PowerShell 5.1+ or 7+)
#
#   irm https://raw.githubusercontent.com/vimal-gondariya/claude-to-figma-mcp/main/install.ps1 | iex
#
# From cmd.exe:
#   powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/vimal-gondariya/claude-to-figma-mcp/main/install.ps1 | iex"
#
#   1. Uses your Node.js 18+; if missing, downloads a portable Node LTS to %USERPROFILE%\.claude-to-figma-mcp-node
#      (checksum verified, no admin rights, nothing installed system-wide)
#   2. Puts this repo in %USERPROFILE%\.claude-to-figma-mcp (git clone, or zip if git is missing)
#   3. Runs scripts\setup.cjs: registers the TalkToFigma MCP server in every AI tool it finds
#
# Uninstall:
#   $env:CTF_UNINSTALL=1; irm https://raw.githubusercontent.com/vimal-gondariya/claude-to-figma-mcp/main/install.ps1 | iex

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"   # makes downloads much faster on PowerShell 5.1
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

$Repo        = "vimal-gondariya/claude-to-figma-mcp"
$Branch      = if ($env:CTF_BRANCH) { $env:CTF_BRANCH } else { "main" }
$Dir         = if ($env:CLAUDE_TO_FIGMA_DIR) { $env:CLAUDE_TO_FIGMA_DIR } else { Join-Path $HOME ".claude-to-figma-mcp" }
$NodeDir     = Join-Path $HOME ".claude-to-figma-mcp-node"
$NodeLtsLine = "22"

function Ok($m)  { Write-Host "  [ok] $m" -ForegroundColor Green }
function Say($m) { Write-Host $m }

# Run a native command without PowerShell 5.1 turning its stderr into a terminating error.
function Invoke-Native {
  param([string]$Exe, [string[]]$Arguments)
  $old = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  try { & $Exe @Arguments 2>&1 | Out-Null } finally { $ErrorActionPreference = $old }
  return $LASTEXITCODE
}

function Test-NodeOk($exe) {
  if (-not $exe -or -not (Test-Path $exe)) { return $false }
  try { return ([int](& $exe -p "process.versions.node.split('.')[0]")) -ge 18 } catch { return $false }
}

function Get-PortableNode {
  $arch = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64" -or $env:PROCESSOR_ARCHITEW6432 -eq "ARM64") { "arm64" }
          elseif ([Environment]::Is64BitOperatingSystem) { "x64" } else { "x86" }
  Say "  Downloading portable Node.js $NodeLtsLine LTS (win-$arch) to $NodeDir ..."
  $base = "https://nodejs.org/dist/latest-v$NodeLtsLine.x"
  $sums = (Invoke-WebRequest "$base/SHASUMS256.txt" -UseBasicParsing).Content -split "`n"
  $line = $sums | Where-Object { $_ -match "\s(node-v[\d.]+-win-$arch\.zip)\s*$" } | Select-Object -First 1
  if (-not $line -or -not ($line.Trim() -match "^([0-9a-f]{64})\s+(node-v[\d.]+-win-$arch\.zip)$")) { throw "No Node.js build found for win-$arch." }
  $want = $Matches[1]; $file = $Matches[2]
  $zip = Join-Path $env:TEMP $file
  Invoke-WebRequest "$base/$file" -OutFile $zip -UseBasicParsing
  if ((Get-FileHash $zip -Algorithm SHA256).Hash.ToLower() -ne $want.ToLower()) { throw "Node.js download checksum mismatch." }
  $tmp = Join-Path $env:TEMP "ctf-node-extract"
  if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
  Expand-Archive $zip -DestinationPath $tmp
  if (Test-Path $NodeDir) { Remove-Item -Recurse -Force $NodeDir }
  Move-Item (Get-ChildItem $tmp | Select-Object -First 1).FullName $NodeDir
  Remove-Item $zip; Remove-Item -Recurse -Force $tmp
  return (Join-Path $NodeDir "node.exe")
}

# ---------- find Node 18+ ----------
$NodeBin = $null
$sys = Get-Command node -ErrorAction SilentlyContinue
if ($sys -and (Test-NodeOk $sys.Source)) { $NodeBin = $sys.Source }
elseif (Test-NodeOk (Join-Path $NodeDir "node.exe")) { $NodeBin = Join-Path $NodeDir "node.exe" }

# ---------- uninstall ----------
if ($env:CTF_UNINSTALL) {
  Say "Uninstalling Claude to Figma MCP"
  $setup = Join-Path $Dir "scripts\setup.cjs"
  if ($NodeBin -and (Test-Path $setup)) { & $NodeBin $setup uninstall }
  elseif (Get-Command claude -ErrorAction SilentlyContinue) { Invoke-Native "claude" @("mcp","remove","TalkToFigma","-s","user") | Out-Null }
  if (Test-Path $Dir)     { Remove-Item -Recurse -Force $Dir;     Ok "Deleted $Dir" }
  if (Test-Path $NodeDir) { Remove-Item -Recurse -Force $NodeDir; Ok "Deleted $NodeDir" }
  Remove-Item Env:\CTF_UNINSTALL
  Say "  In Figma: Plugins > Development > Manage plugins in development > remove 'Claude to Figma MCP'."
  return
}

Say "Installing Claude to Figma MCP"
if (-not $NodeBin) { $NodeBin = Get-PortableNode }
Ok "Node.js $(& $NodeBin -v) at $NodeBin"

# ---------- get the code ----------
$git = Get-Command git -ErrorAction SilentlyContinue
if ((Test-Path (Join-Path $Dir ".git")) -and $git) {
  if ((Invoke-Native "git" @("-C",$Dir,"fetch","--quiet","--depth","1","origin",$Branch)) -ne 0) { throw "git fetch failed" }
  if ((Invoke-Native "git" @("-C",$Dir,"checkout","--quiet","-B",$Branch,"FETCH_HEAD")) -ne 0) { throw "git checkout failed" }
  Ok "Updated $Dir"
} elseif ($git) {
  if (Test-Path $Dir) { Remove-Item -Recurse -Force $Dir }
  if ((Invoke-Native "git" @("clone","--quiet","--depth","1","-b",$Branch,"https://github.com/$Repo.git",$Dir)) -ne 0) { throw "git clone failed" }
  Ok "Cloned to $Dir"
} else {
  if (Test-Path $Dir) { Remove-Item -Recurse -Force $Dir }
  $zip = Join-Path $env:TEMP "claude-to-figma-mcp.zip"
  $tmp = Join-Path $env:TEMP "claude-to-figma-mcp-extract"
  Invoke-WebRequest "https://codeload.github.com/$Repo/zip/refs/heads/$Branch" -OutFile $zip -UseBasicParsing
  if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
  Expand-Archive $zip -DestinationPath $tmp
  Move-Item (Get-ChildItem $tmp | Select-Object -First 1).FullName $Dir
  Remove-Item $zip; Remove-Item -Recurse -Force $tmp
  Ok "Downloaded to $Dir (git not found, used zip)"
}

# ---------- register in AI tools + next steps (same code on every OS) ----------
$env:CTF_NODE = $NodeBin
& $NodeBin (Join-Path $Dir "scripts\setup.cjs") install
Remove-Item Env:\CTF_NODE -ErrorAction SilentlyContinue
