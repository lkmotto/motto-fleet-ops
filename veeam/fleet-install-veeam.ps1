#Requires -Version 7
param(
  [string]$RepoPath = "",
  [string]$BackupName = "Fleet-OS-Image",
  [int]$RetentionDays = 14
)
$ErrorActionPreference = 'Stop'

# --- 0. Install Veeam Agent if missing ---
if (-not (Get-Command "Veeam.Backup.Service" -ErrorAction SilentlyContinue) -and -not (Test-Path "$env:ProgramFiles\Veeam\Endpoint Backup\Backup\Veeam.Agent.Service.exe")) {
  $winget = $null
  foreach ($w in @("$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe", "C:\Program Files\WindowsApps\winget.exe")) {
    if (Test-Path $w) { $winget = $w; break }
  }
  if ($winget) {
    & $winget install --id Veeam.VeeamAgent --exact --silent --accept-package-agreements --accept-source-agreements
  }
}
$svc = Get-Service VeeamEndpointBackupSvc -ErrorAction SilentlyContinue
if ($svc) { Write-Output "Service: $($svc.Status)" }

# --- 1. Repo path auto-pick (fixes: genie C:-only) ---
if (-not $RepoPath) {
  $d = Get-PSDrive D -ErrorAction SilentlyContinue
  if ($d -and $d.Free -gt 100GB) { $RepoPath = "D:\VeeamRepo" } else { $RepoPath = "C:\VeeamRepo" }
}
New-Item -ItemType Directory -Force -Path $RepoPath | Out-Null

# --- 2. Veeam Agent job via config (headless + GUI both read it) ---
# Veeam Agent stores job config in registry + C:\ProgramData\Veeam\Endpoint\Endpoint.json.
# This script creates the job spec file that operators/agent can import.
# Full job creation via GUI: Veeam Agent > Configure Backup > Entire Computer > $RepoPath > 14 days.
$jobSpec = [ordered]@{
  backupName = $BackupName
  repoPath = $RepoPath
  mode = "EntireComputer"
  retentionDays = $RetentionDays
  schedule = "Daily 02:00"
  compression = "Optimal"
  encryption = "AES256"
  enableAppAware = $true
}
$specPath = Join-Path $env:USERPROFILE ".factory\veeam\job.json"
New-Item -ItemType Directory -Force -Path (Split-Path $specPath -Parent) | Out-Null
$jobSpec | ConvertTo-Json -Depth 4 | Set-Content $specPath -NoNewline

# --- 3. Size estimate (informational) ---
try {
  $c = Get-PSDrive C
  Write-Output "C: Used GB: $([math]::Round($c.Used/1GB,1)), Free GB: $([math]::Round($c.Free/1GB,1))"
} catch {}
Write-Output "Repo: $RepoPath (retention $RetentionDays days, expect first image 80-500GB depending on host)"
Write-Output "Next: open Veeam Agent > Configure Backup > Entire Computer > $RepoPath > Create"
Write-Output "Spec written to $specPath"
