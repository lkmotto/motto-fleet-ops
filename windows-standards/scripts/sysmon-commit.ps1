#Requires -Version 5.1
<#
.SYNOPSIS
  Daily (or manual) Sysmon digest commit for Legion. Runs UNELEVATED:
  the harvest itself goes through the SYSTEM elevation daemon, then this
  script commits the redacted digest + hashed baseline to motto-fleet-ops.
  Safe for a PUBLIC repo: digest contains leaf process names and public
  endpoints only; baseline contains SHA256 compound keys only.

  Schedule: register via register-sysmon-harvest.ps1 (task runs daily,
  ~07:40, as lkmot; harvest step elevates via daemon, no UAC prompt).
#>
[CmdletBinding()]
param(
  [string]$RepoPath = 'C:\Users\lkmot\motto-fleet-ops',
  [string]$ElevatePs1 = 'C:\Users\lkmot\elevation-daemon\elevate.ps1'
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$baseDir = Join-Path $RepoPath 'windows-standards\sysmon'
$baseline = Join-Path $baseDir 'baseline.json'
$harvestPs1 = Join-Path $RepoPath 'windows-standards\scripts\sysmon-harvest.ps1'
$date = Get-Date -Format 'yyyy-MM-dd'
$digest = Join-Path $baseDir "digest-$date.md"

New-Item -ItemType Directory -Force -Path $baseDir | Out-Null
$cmd = "& '$harvestPs1' -Mode Harvest -BaselinePath '$baseline' -OutPath '$digest' -MaxEvents 50000 -UpdateBaseline"
& $ElevatePs1 $cmd
if ($LASTEXITCODE -ne 0) { throw "elevated harvest failed ($LASTEXITCODE)" }

Push-Location $RepoPath
try {
  git add -- windows-standards/sysmon/
  $dirty = git status --porcelain -- windows-standards/sysmon/
  if ($dirty) {
    git commit -m "chore(sysmon): daily harvest digest $date" -m "Co-authored-by: factory-droid[bot] <138933559+factory-droid[bot]@users.noreply.github.com>"
    "COMMITTED digest-$date.md"
  } else {
    "NO_CHANGES window covered by baseline"
  }
} finally { Pop-Location }
