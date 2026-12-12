<#
.SYNOPSIS
  Fleet standard: ETW capture + crash forensics (adopted 2026-12-12).
  Pilots on Legion: logman is denied at Medium integrity; via the SYSTEM
  elevation daemon (C:\Users\lkmot\elevation-daemon\elevate.ps1) capture
  succeeds. logman writes a split file (<name>_000001.etl); tracerpt decodes
  it to CSV. Sysmon operational log queries also require elevation.

.PARAMETER Mode
  Capture   - Elevated ETW trace via logman, decoded with tracerpt to CSV.
            Run through the elevation daemon, e.g.:
            elevate.ps1 "& '.\etw-capture.ps1' -Mode Capture"
  Forensics - No elevation. Recent Application crash events (ID 1000) plus
            PowerShell operational log counts. Always run this first.
  Decode    - Decode an existing .etl to CSV with tracerpt.
#>
[CmdletBinding()]
param(
  [ValidateSet('Capture','Forensics','Decode')]
  [string]$Mode = 'Forensics',
  [string]$Provider = 'Microsoft-Windows-PowerShell',
  [int]$DurationSec = 5,
  [string]$OutputPath = "$env:TEMP\fleet-etw.etl",
  [int]$MaxEvents = 10
)

$ErrorActionPreference = 'Continue'

switch ($Mode) {
  'Forensics' {
    "--- Application crashes (Event 1000), last $MaxEvents ---"
    Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000 } -MaxEvents $MaxEvents |
      ForEach-Object { "$($_.TimeCreated) $($_.ProviderName) $($_.Message.Split([char]10)[0])" }
    "--- PowerShell operational logs ---"
    Get-WinEvent -ListLog '*PowerShell*' |
      Select-Object LogName, RecordCount, IsEnabled | Format-Table -AutoSize | Out-String | Write-Output
  }
  'Capture' {
    $setName = 'FleetPilot'
    Remove-Item $OutputPath -ErrorAction SilentlyContinue
    logman create trace $setName -ow -o $OutputPath -p $Provider 0xFF 5
    if ($LASTEXITCODE -ne 0) { throw "logman create failed ($LASTEXITCODE) - elevation required (use elevate.ps1)" }
    logman start $setName
    Start-Sleep -Seconds $DurationSec
    logman stop $setName
    logman delete $setName
    $etl = Get-ChildItem ($OutputPath -replace '\.etl$', '_*.etl'), $OutputPath -ErrorAction SilentlyContinue |
      Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $etl) { throw "ETL not found near $OutputPath" }
    "ETL_OK $($etl.FullName) bytes=$($etl.Length)"
    $csv = $OutputPath -replace '\.etl$', '.csv'
    tracerpt $etl.FullName -o $csv -of CSV
    "CSV $csv lines=$((Get-Content $csv).Count)"
  }
  'Decode' {
    $csv = $OutputPath -replace '\.etl$', '.csv'
    tracerpt $OutputPath -o $csv -of CSV
    "CSV $csv lines=$((Get-Content $csv).Count)"
  }
}
