@echo off
rem Claude to Figma MCP - double-click installer for Windows (runs install.ps1).
rem   install.cmd            install / update
rem   install.cmd uninstall  remove
if /I "%~1"=="uninstall" set CTF_UNINSTALL=1
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/vimal-gondariya/claude-to-figma-mcp/main/install.ps1 | iex"
echo.
pause
