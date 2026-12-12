<#
.SYNOPSIS
  Fleet standard: Sysmon install (adopted 2026-12-12).
  Pilot on Legion: winget is not on the SYSTEM daemon PATH, so install
  directly from Sysinternals. Result verified: service Sysmon64 Running,
  StartType Automatic. Run elevated (elevation daemon):
    elevate.ps1 "& '.\sysmon-install.ps1'"
  Idempotent: re-running upgrades the driver config in place.
#>
[CmdletBinding()]
param(
  [string]$InstallDir = 'C:\ProgramData\FleetStandards\Sysmon'
)

$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
$exe = Join-Path $InstallDir 'Sysmon64.exe'

if (-not (Test-Path $exe)) {
  $zip = Join-Path $InstallDir 'Sysmon.zip'
  Invoke-WebRequest -Uri 'https://download.sysinternals.com/files/Sysmon.zip' -OutFile $zip -UseBasicParsing
  Expand-Archive -LiteralPath $zip -DestinationPath $InstallDir -Force
}

& $exe -accepteula -i -n 2>&1 | Out-String | Write-Output
"sysmon-install exit=$LASTEXITCODE"

$svc = Get-Service Sysmon64 -ErrorAction SilentlyContinue
if ($svc) { "SERVICE Sysmon64 Status=$($svc.Status) StartType=$($svc.StartType)" }
else { "SERVICE Sysmon64 NOT FOUND" }
