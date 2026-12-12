<#
.SYNOPSIS
  Registers the daily Sysmon harvest task (07:40 local, as lkmot).
  The task itself is unelevated; sysmon-commit.ps1 elevates only the
  harvest step via the SYSTEM daemon pipe. Re-run to update.
#>
[CmdletBinding()]
param(
  [string]$RepoPath = 'C:\Users\lkmot\motto-fleet-ops',
  [string]$TaskName = 'FleetSysmonHarvest'
)

$ErrorActionPreference = 'Stop'
$script = Join-Path $RepoPath 'windows-standards\scripts\sysmon-commit.ps1'
$action = New-ScheduledTaskAction -Execute 'pwsh.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -RepoPath `"$RepoPath`""
$trigger = New-ScheduledTaskTrigger -Daily -At 7:40am
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 20)
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings -Description 'Daily Sysmon novelty harvest: elevated read via daemon, commits redacted digest + hashed baseline to motto-fleet-ops (public-safe).' -Force | Out-Null
$task = Get-ScheduledTask -TaskName $TaskName
"TASK $TaskName state=$($task.State) next=$((Get-ScheduledTaskInfo -TaskName $TaskName).NextRunTime)"
