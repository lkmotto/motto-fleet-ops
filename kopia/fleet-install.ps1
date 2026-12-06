#Requires -Version 7
param(
  [string]$RepoPath = "",
  [string]$SourcePath = ""
)
$ErrorActionPreference = 'Stop'

# --- 0. Locate Kopia (fixes: genie winget-broken, mottoserver winget-ok, legion winget-ok) ---
$kopia = $null
if (Get-Command kopia -ErrorAction SilentlyContinue) {
  $kopia = (Get-Command kopia -ErrorAction SilentlyContinue).Source
} else {
  # Search common locations in order (winget link, manual dirs, PATH)
  $candidates = @(
    "$env:LOCALAPPDATA\Microsoft\WinGet\Links\kopia.exe",
    "C:\Users\$env:USERNAME\kopia\kopia-0.23.1-windows-x64\kopia.exe",
    "C:\Program Files\Kopia\kopia.exe"
  )
  foreach ($c in $candidates) { if ($c -and (Test-Path $c)) { $kopia = $c; break } }
}

# --- 1. Install Kopia if missing (fixes: winget stub broken -> direct zip fallback) ---
if (-not $kopia) {
  $winget = $null
  foreach ($w in @("$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe", "C:\Program Files\WindowsApps\winget.exe")) {
    if (Test-Path $w) { $winget = $w; break }
  }
  if ($winget) {
    & $winget install --id Kopia.KopiaCLI --exact --silent --accept-package-agreements --accept-source-agreements
    $kopia = "$env:LOCALAPPDATA\Microsoft\WinGet\Links\kopia.exe"
  }
}
if (-not $kopia -or -not (Test-Path $kopia)) {
  # Direct zip fallback (tested on genie)
  $zipUrl = "https://github.com/kopia/kopia/releases/download/v0.23.1/kopia-0.23.1-windows-x64.zip"
  $dest = "C:\Users\$env:USERNAME\kopia"
  $zip = Join-Path $dest "kopia.zip"
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  Invoke-WebRequest -Uri $zipUrl -OutFile $zip -UseBasicParsing
  Expand-Archive -Path $zip -DestinationPath $dest -Force
  $kopia = (Get-ChildItem $dest -Recurse -Filter kopia.exe | Select-Object -First 1).FullName
}
& $kopia --version

# --- 2. Repo path auto-pick (fixes: genie C:-only vs legion/motto D:) ---
if (-not $RepoPath) {
  $d = Get-PSDrive D -ErrorAction SilentlyContinue
  if ($d -and $d.Free -gt 50GB) { $RepoPath = "D:\KopiaRepo" } else { $RepoPath = "C:\KopiaRepo" }
}
New-Item -ItemType Directory -Force -Path $RepoPath | Out-Null

# --- 3. Config + password (fixes: PS5.1 RandomNumberGenerator compat) ---
$cfgDir = Join-Path $env:USERPROFILE ".factory\kopia"
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
$cfg = Join-Path $cfgDir "repository.config"
$pwFile = Join-Path $cfgDir "pw.txt"
if (-not (Test-Path $pwFile)) {
  $bytes = New-Object byte[] 24
  [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
  $pw = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+','-').Replace('/','_')
  [System.IO.File]::WriteAllText($pwFile, $pw)
  icacls $pwFile /inheritance:r /grant:r "$env:USERNAME:F" | Out-Null
}
$env:KOPIA_PASSWORD = Get-Content $pwFile -Raw

# --- 4. Repo + policy + init snapshot ---
& $kopia --config-file $cfg repository create filesystem --path $RepoPath --persist-credentials
$src = if ($SourcePath) { $SourcePath } else { Join-Path $env:USERPROFILE "Desktop" }
& $kopia --config-file $cfg policy set $src --compression=gzip --keep-daily=14 --keep-weekly=8 --keep-monthly=12 --keep-annual=3 --keep-latest=20
& $kopia --config-file $cfg snapshot create $src --description ("fleet-init-" + $env:COMPUTERNAME)
& $kopia --config-file $cfg snapshot list $src

# --- 5. Install kopia-mcp without git (fixes: remotes have no git) ---
$py = $null
foreach ($c in @(
  "$env:LOCALAPPDATA\Programs\Python\Python314\python.exe",
  "C:\Python314\python.exe",
  "C:\Program Files\Python314\python.exe",
  "C:\Users\$env:USERNAME\Python314\python.exe"
)) { if (Test-Path $c) { $py = $c; break } }
if (-not $py) {
  # Portable embed fallback (tested on genie)
  $zipUrl = "https://www.python.org/ftp/python/3.14.10/python-3.14.10-embed-amd64.zip"
  $dest = "C:\Users\$env:USERNAME\Python314"
  $zip = "C:\Users\$env:USERNAME\python-embed.zip"
  Invoke-WebRequest -Uri $zipUrl -OutFile $zip -UseBasicParsing
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  Expand-Archive -Path $zip -DestinationPath $dest -Force
  $py = Join-Path $dest "python.exe"
  $pth = Get-ChildItem $dest -Filter "python*._pth" | Select-Object -First 1 -ExpandProperty FullName
  if ($pth) {
    $c = Get-Content $pth -Raw
    $c = $c -replace '#import site','import site'
    Set-Content $pth -Value $c -NoNewline
  }
  & $py (Join-Path $dest "get-pip.py") 2>&1 | Out-Null
  if (-not (Test-Path (Join-Path $dest "get-pip.py"))) {
    Invoke-WebRequest -Uri "https://bootstrap.pypa.io/get-pip.py" -OutFile (Join-Path $dest "get-pip.py") -UseBasicParsing
    & $py (Join-Path $dest "get-pip.py")
  }
}
& $py --version
& $py -m pip install "mcp>=1.6.0,<2" hatchling editables
$stage = Join-Path $env:USERPROFILE "kopia-mcp"
if (-not (Test-Path (Join-Path $stage "pyproject.toml"))) {
  New-Item -ItemType Directory -Force -Path "$stage\src\kopia_mcp" | Out-Null
  $base = "https://raw.githubusercontent.com/devpoole2907/kopia-mcp/main"
  foreach ($f in @("pyproject.toml","README.md")) {
    Invoke-WebRequest -Uri "$base/$f" -OutFile (Join-Path $stage $f) -UseBasicParsing
  }
  foreach ($f in @("src/kopia_mcp/server.py","src/kopia_mcp/__init__.py")) {
    $dest = Join-Path $stage ($f -replace '/','\')
    Invoke-WebRequest -Uri "$base/$f" -OutFile $dest -UseBasicParsing
  }
}
& $py -m pip install -e $stage --no-build-isolation
$mcpExe = (Get-Command kopia-mcp -ErrorAction SilentlyContinue).Source
if (-not $mcpExe) { $mcpExe = Join-Path (Split-Path $py) "Scripts\kopia-mcp.exe" }
Write-Output "KOPIA=$kopia"
Write-Output "PY=$py"
Write-Output "MCP=$mcpExe"
Write-Output "REPO=$RepoPath"
Write-Output "CFG=$cfg"
Write-Output "OK fleet-init complete"
