#Requires -Version 7
param(
  [string]$RepoPath = "D:\KopiaRepo",
  [string]$SourcePath = "$env:USERPROFILE\Desktop\Motto-Workfiles"
)
$ErrorActionPreference = 'Stop'
$vol = (Get-PSDrive -Name ([IO.Path]::GetPathRoot((Resolve-Path $RepoPath 2>$null || $RepoPath))) -ErrorAction SilentlyContinue) # no-op guard
New-Item -ItemType Directory -Force -Path $RepoPath | Out-Null
$kopia = "kopia"
if (-not (Get-Command kopia -ErrorAction SilentlyContinue)) {
  $candidate = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\kopia.exe"
  if (Test-Path $candidate) { $kopia = $candidate }
}
$cfgDir = Join-Path $env:USERPROFILE ".factory\kopia"
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
$cfg = Join-Path $cfgDir "repository.config"
$pwFile = Join-Path $cfgDir "pw.txt"
if (-not (Test-Path $pwFile)) {
  [System.IO.File]::WriteAllText($pwFile, (([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(24) | ForEach-Object { [Convert]::ToBase64String($_).TrimEnd('=') }) -join ''))
  icacls $pwFile /inheritance:r /grant:r "$env:USERNAME:F" | Out-Null
}
$env:KOPIA_PASSWORD = Get-Content $pwFile -Raw
& $kopia --config-file $cfg repository create filesystem --path $RepoPath --persist-credentials
& $kopia --config-file $cfg policy set $SourcePath --compression=gzip --keep-daily=14 --keep-weekly=8 --keep-monthly=12 --keep-annual=3 --keep-latest=20
& $kopia --config-file $cfg snapshot create $SourcePath --description "fleet-init-$env:COMPUTERNAME"
& $kopia --config-file $cfg snapshot list $SourcePath
Write-Host "OK: repo $RepoPath cfg $cfg"
