#Requires -Version 7.0
<#
.SYNOPSIS
  Fleet standard: PowerShell 7 parallelism (adopted 2026-12-12).
  Pilot evidence on Legion: 16 x Start-Sleep 100ms sequential 1.77s vs
  ForEach-Object -Parallel (ThrottleLimit 16) 0.29s = 6.1x speedup.
  $using: variable capture and Start-ThreadJob also verified working.

.DESCRIPTION
  Rules going forward:
  1. Fleet fan-out MUST use ForEach-Object -Parallel with -ThrottleLimit,
     not sequential loops. Use Start-ThreadJob for independent long-running
     work; Start-Job (child process) only when isolation is required.
  2. Parallel blocks do NOT share outer variables. Capture with $using:var.
  3. Fleet pwsh scripts set $PSNativeCommandUseErrorActionPreference = $true
     so failing native commands (ssh, winget) stop the pipeline.

  Without -Benchmark: ping-probes the target hosts in parallel.
  From CLI, -HostsList takes ONE comma-joined string; the script splits it.
  With -Benchmark: reproduces the pilot benchmark (seq vs parallel).
#>
[CmdletBinding()]
param(
  [string]$HostsList = '127.0.0.1,192.168.1.120',
  [int]$ThrottleLimit = 3,
  [switch]$Benchmark
)

$PSNativeCommandUseErrorActionPreference = $true
$ErrorActionPreference = 'Continue'

if ($Benchmark) {
  $items = 1..16
  $seqSec = (Measure-Command { $items | ForEach-Object { Start-Sleep -Milliseconds 100; $_ } | Out-Null }).TotalSeconds
  $parSec = (Measure-Command { $items | ForEach-Object -Parallel { Start-Sleep -Milliseconds 100; $_ } -ThrottleLimit 16 | Out-Null }).TotalSeconds
  $factor = 10
  $usingResult = 1..3 | ForEach-Object -Parallel { $_ * $using:factor }
  "SEQ=$([math]::Round($seqSec,2))s PAR=$([math]::Round($parSec,2))s speedup=$([math]::Round($seqSec/$parSec,1))x using=$($usingResult -join ',')"
  return
}

$targets = @($HostsList -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })

$sw = [System.Diagnostics.Stopwatch]::StartNew()
$results = $targets | ForEach-Object -Parallel {
  $hostName = $_
  $ping = [System.Net.NetworkInformation.Ping]::new()
  try {
    $reply = $ping.Send($hostName, 2000)
    [pscustomobject]@{ Host = $hostName; Reachable = ($reply.Status -eq 'Success'); Ms = $reply.RoundtripTime; Status = $reply.Status.ToString() }
  } catch {
    [pscustomobject]@{ Host = $hostName; Reachable = $false; Ms = $null; Status = $_.Exception.Message }
  } finally {
    $ping.Dispose()
  }
} -ThrottleLimit $ThrottleLimit
$sw.Stop()

$results | Format-Table -AutoSize | Out-String | Write-Output
"elapsed=$([math]::Round($sw.Elapsed.TotalSeconds,2))s throttle=$ThrottleLimit hosts=$($targets.Count)"
