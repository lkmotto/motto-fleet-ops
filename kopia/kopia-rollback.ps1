param(
  [string]$ConfigPath = $env:KOPIA_CONFIG_PATH,
  [string]$KopiaBinary = "kopia"
)
$ErrorActionPreference = 'Stop'
# Auto-detect kopia binary if not on PATH
if (-not (Get-Command $KopiaBinary -ErrorAction SilentlyContinue)) {
  $candidate = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\kopia.exe"
  if (Test-Path $candidate) { $KopiaBinary = $candidate }
}
# Load password from local pw.txt if env not set
if (-not $env:KOPIA_PASSWORD -and $ConfigPath) {
  $pwFile = Join-Path (Split-Path $ConfigPath -Parent) "pw.txt"
  if (Test-Path $pwFile) { $env:KOPIA_PASSWORD = Get-Content $pwFile -Raw }
}
$script:cfg = if ($ConfigPath) { $ConfigPath } else { Join-Path $env:USERPROFILE ".factory\kopia\repository.config" }
function Run-Kopia { param([string[]]$Args_) & $KopiaBinary --config-file $script:cfg @Args_ }
$action = if ($args.Count -gt 0) { ($args | Where-Object { $_ -and $_ -notmatch '^-' } | Select-Object -First 1) } else { "status" }
switch ($action) {
  'pre-change' {
    $desc = ($args | Where-Object { $_ -match '^-Description' } | Select-Object -Last 1)
    $label = if ($desc) { "pre-change-$desc-$(Get-Date -Format 'yyyyMMdd-HHmmss')" } else { "pre-change-auto-$(Get-Date -Format 'yyyyMMdd-HHmmss')" }
    $source = ($args | Where-Object { $_ -match '^-Source' } | Select-Object -Last 1)
    if (-not $source) { $source = "$env:USERPROFILE\Desktop\Motto-Workfiles" }
    Run-Kopia @('snapshot','create',$source,'--description',$label)
    Run-Kopia @('snapshot','list',$source) | Select-Object -Last 5
  }
  'list' { Run-Kopia @('snapshot','list', "$env:USERPROFILE\Desktop\Motto-Workfiles") }
  'status' { Run-Kopia @('repository','status') }
  'snapshot' { Run-Kopia @('snapshot','list') }
  default { Run-Kopia @($args) }
}
