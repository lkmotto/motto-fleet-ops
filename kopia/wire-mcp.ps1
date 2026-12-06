#Requires -Version 7
param(
  [string]$ConfigPath = "$env:USERPROFILE\.factory\kopia\repository.config"
)
$ErrorActionPreference = 'Stop'
$cfgDir = Split-Path $ConfigPath -Parent
$pwFile = Join-Path $cfgDir "pw.txt"
$env:KOPIA_PASSWORD = Get-Content $pwFile -Raw
# install kopia-mcp (already cloned devpoole2907/kopia-mcp on Legion; install via pip)
python -m pip install --upgrade "mcp>=1.6.0,<2"
python -m pip install git+https://github.com/devpoole2907/kopia-mcp.git
$kopiaExe = "kopia"
if (-not (Get-Command kopia -ErrorAction SilentlyContinue)) {
  $c = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\kopia.exe"
  if (Test-Path $c) { $kopiaExe = $c }
}
$mcpExe = (Get-Command kopia-mcp -ErrorAction SilentlyContinue).Source
if (-not $mcpExe) { $mcpExe = Join-Path $env:APPDATA "Python\Python314\Scripts\kopia-mcp.exe" }
Write-Host "kopia: $kopiaExe"
Write-Host "kopia-mcp: $mcpExe"
Write-Host "Config: $ConfigPath"
Write-Host "Add to Factory mcp.json (kopia server) — see README.md"
