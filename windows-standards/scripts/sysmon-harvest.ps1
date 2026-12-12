<#
.SYNOPSIS
  Fleet standard: Sysmon harvester (adopted 2026-12-12, pilot Legion).
  Reads the Sysmon Operational log (elevation required), extracts ONLY
  novelty vs a committed baseline: first-seen parent->child process pairs,
  first-seen external endpoints (IP:port, hostname), and rare event IDs.
  Emits a redacted Markdown digest. NEVER emits raw command lines, full
  process paths, private IPs, users, or event payloads - command lines can
  carry tokens/secrets. Designed for a PUBLIC repo.

  Exclusions (pilot-tuned 2026-12-12): loopback, RFC1918, LINK-LOCAL,
  Tailscale CGNAT 100.64/10, multicast/broadcast, and well-known DNS
  resolvers on port 53 (1.1.1.1, 8.8.8.8, 100.100.100.100). Novel hostnames
  also exclude CDN resolver noise.

  Runs under Windows PowerShell 5.1 (the elevation daemon host) and PS 7.
  Run elevated, e.g.:
    elevate.ps1 "& '.\sysmon-harvest.ps1' -BaselinePath baseline.json -OutPath digest.md"
  Baseline stores COMPOUND keys only ("child|parent", "ip:port|hostname")
  as SHA256 hashes, never plaintext pairs. Mode Stats prints log health
  plus top-talkers (leaf names only) for triage.

  Pilot (12 Dec 2026, ~2h, 34,883 records / 38 MB): seed pass found 153
  pairs / 1,154 endpoints before exclusions; persistent connects to
  185.132.132.26:4445 (478) and a wscript -> powershell chain surfaced.
#>
[CmdletBinding()]
param(
  [ValidateSet('Harvest','Stats')] [string]$Mode = 'Harvest',
  [string]$BaselinePath = '.\sysmon-baseline.json',
  [string]$OutPath = '.\sysmon-digest.md',
  [int]$MaxEvents = 50000,
  [int]$TopN = 20,
  [switch]$UpdateBaseline
)

$ErrorActionPreference = 'Continue'

function Get-Fields($Event) {
  $hash = @{}
  try {
    [xml]$xml = $Event.ToXml()
    foreach ($data in $xml.Event.EventData.Data) { $hash[$data.Name] = $data.'#text' }
  } catch { }
  return $hash
}

function Leaf([string]$Path) {
  if (-not $Path) { return '' }
  $name = Split-Path -Leaf $Path
  $name = $name -replace '\.exe$', ''
  $name = $name -replace '[^A-Za-z0-9._-]', '_'
  return $name
}

function HashKey([string]$Plain) {
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($Plain.ToLowerInvariant())
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try { return ([System.BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-','').Substring(0,16) }
  finally { $sha.Dispose() }
}

function Test-ExcludedIp([string]$Ip, [string]$Port) {
  if (-not $Ip) { return $true }
  if ($Ip -match '^(127\.|10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.|0\.|169\.254\.|224\.|239\.|255\.)') { return $true }
  if ($Ip -match '^(::1|fe80:|fd[0-9a-f]{2}:|ff0)') { return $true }
  if ($Port -eq '53' -and $Ip -match '^(1\.1\.1\.1|1\.0\.0\.1|8\.8\.8\.8|8\.8\.4\.4|100\.100\.100\.100)$') { return $true }
  return $false
}

$events = Get-WinEvent -LogName 'Microsoft-Windows-Sysmon/Operational' -MaxEvents $MaxEvents -ErrorAction Stop
$log = Get-WinEvent -ListLog 'Microsoft-Windows-Sysmon/Operational'

if ($Mode -eq 'Stats') {
  $procs = @(); $conns = @(); $ids = $events | Group-Object Id | Sort-Object Count -Descending
  foreach ($e in $events) {
    $f = Get-Fields $e
    if ($e.Id -eq 1) { $procs += [pscustomobject]@{ Image = (Leaf $f.Image); Parent = (Leaf $f.ParentImage) } }
    elseif ($e.Id -eq 3) { $conns += [pscustomobject]@{ Image = (Leaf $f.Image); IP = $f.DestinationIp; Host = $f.DestinationHostname; Port = $f.DestinationPort } }
  }
  "LOG records=$($log.RecordCount) sizeMB=$([math]::Round($log.FileSize/1MB,2)) maxMB=$([math]::Round($log.MaximumSizeInBytes/1MB,0))"
  "COUNTS " + (($ids | ForEach-Object { "ID$($_.Name)=$($_.Count)" }) -join ' ')
  "TOP-PROCESSES"
  $procs | Group-Object Image | Sort-Object Count -Descending | Select-Object -First $TopN |
    ForEach-Object { "  $($_.Count) $($_.Name)" }
  "TOP-PAIRS"
  $procs | Group-Object Parent,Image | Sort-Object Count -Descending | Select-Object -First $TopN |
    ForEach-Object { "  $($_.Count) $(($_.Name -join ' -> '))" }
  $ext = $conns | Where-Object { -not (Test-ExcludedIp $_.IP $_.Port) }
  "EXTERNAL connects=$($ext.Count) endpoints=$(($ext | Group-Object IP,Port).Count)"
  "TOP-EXTERNAL"
  $ext | Group-Object IP,Host,Port | Sort-Object Count -Descending | Select-Object -First $TopN |
    ForEach-Object { "  $($_.Count) $($_.Name -replace ', -', '')" }
  return
}

# Harvest mode: novelty vs baseline of hashed compound keys only.
$baseline = @{ pairs = @{}; endpoints = @{}; hosts = @{}; updated = $null; host = $env:COMPUTERNAME }
if (Test-Path $BaselinePath) {
  try {
    $parsed = Get-Content $BaselinePath -Raw | ConvertFrom-Json
    foreach ($sect in 'pairs','endpoints','hosts') {
      $obj = $parsed.$sect
      if ($obj) {
        foreach ($prop in $obj.PSObject.Properties) { $baseline[$sect][$prop.Name] = [string]$prop.Value }
      }
    }
    if ($parsed.updated) { $baseline.updated = $parsed.updated }
  } catch { }
}

$newPairs = @{}; $newEndpoints = @{}; $newHosts = @{}
$rare = @{}
foreach ($e in $events) {
  if ($e.Id -notin @(1,3,5)) {
    $cur = 0; if ($rare.ContainsKey($e.Id)) { $cur = [int]$rare[$e.Id] }
    $rare[$e.Id] = $cur + 1
  }
  $f = Get-Fields $e
  if ($e.Id -eq 1) {
    $child = Leaf $f.Image; $parent = Leaf $f.ParentImage
    if ($child -and $parent) {
      $key = HashKey "$child|$parent"
      if (-not $baseline.pairs.ContainsKey($key) -and -not $newPairs.ContainsKey($key)) {
        $newPairs[$key] = "$parent -> $child"
      }
    }
  } elseif ($e.Id -eq 3) {
    $ip = $f.DestinationIp; $port = $f.DestinationPort; $hostname = $f.DestinationHostname
    if ($ip -and -not (Test-ExcludedIp $ip $port)) {
      $ekey = HashKey "$ip`:$port"
      if (-not $baseline.endpoints.ContainsKey($ekey) -and -not $newEndpoints.ContainsKey($ekey)) {
        $label = if ($hostname -and $hostname -ne '-') { "$ip`:$port ($hostname)" } else { "$ip`:$port" }
        $newEndpoints[$ekey] = $label
      }
    }
    if ($hostname -and $hostname -ne '-' -and $hostname -notmatch '^(one\.one|dns\.google|magicdns|mdns)') {
      $hkey = HashKey $hostname
      if (-not $baseline.hosts.ContainsKey($hkey) -and -not $newHosts.ContainsKey($hkey)) {
        $newHosts[$hkey] = $hostname
      }
    }
  }
}

$md = @()
$md += "# Sysmon harvest - $env:COMPUTERNAME - $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
$md += ""
$md += "Window: $($events[-1].TimeCreated) .. $($events[0].TimeCreated) | events=$($events.Count) | log records=$($log.RecordCount) sizeMB=$([math]::Round($log.FileSize/1MB,2))/$([math]::Round($log.MaximumSizeInBytes/1MB,0))"
$md += ""
$md += "## Novel process pairs (first seen vs baseline)"
if ($newPairs.Count) { $newPairs.Values | Sort-Object | ForEach-Object { $md += "- ``$_``" } } else { $md += "- none" }
$md += ""
$md += "## Novel external endpoints (first seen IP:port)"
if ($newEndpoints.Count) { $newEndpoints.Values | Sort-Object | ForEach-Object { $md += "- ``$_``" } } else { $md += "- none" }
$md += ""
$md += "## Novel hostnames (first seen, CDN/DNS noise excluded)"
if ($newHosts.Count) { $newHosts.Values | Sort-Object | ForEach-Object { $md += "- ``$_``" } } else { $md += "- none" }
$md += ""
$md += "## Rare event IDs in window"
if ($rare.Count) { $rare.GetEnumerator() | Sort-Object Name | ForEach-Object { $md += "- ID $($_.Key): $($_.Value)" } } else { $md += "- none" }
$md | Set-Content -LiteralPath $OutPath -Encoding utf8

if ($UpdateBaseline) {
  foreach ($k in @($newPairs.Keys)) { $baseline.pairs[$k] = $newPairs[$k] }
  foreach ($k in @($newEndpoints.Keys)) { $baseline.endpoints[$k] = $newEndpoints[$k] }
  foreach ($k in @($newHosts.Keys)) { $baseline.hosts[$k] = $newHosts[$k] }
  $baseline.updated = (Get-Date -Format 'o')
  $baseline.host = $env:COMPUTERNAME
  ($baseline | ConvertTo-Json -Depth 4) | Set-Content -LiteralPath $BaselinePath -Encoding utf8
  "BASELINE_UPDATED pairs+=$($newPairs.Count) endpoints+=$($newEndpoints.Count) hosts+=$($newHosts.Count)"
}
"DIGEST $OutPath novelPairs=$($newPairs.Count) novelEndpoints=$($newEndpoints.Count) novelHosts=$($newHosts.Count) rareIds=$($rare.Count)"
