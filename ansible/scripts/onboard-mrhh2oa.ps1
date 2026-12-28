# onboarding for DESKTOP-MRHH2OA (192.168.1.151) - run elevated on that box
# Sets up: OpenSSH server + fleet key, AllowInsecureGuestAuth, guest creds, TOTAL shortcut
$ErrorActionPreference='Continue'
$log = "C:\Users\Public\mrhh2oa-onboard.log"
"START $(Get-Date) host=$env:COMPUTERNAME user=$(whoami)" | Out-File $log -Encoding utf8
try {
  $cap = Get-WindowsCapability -Online -Name 'OpenSSH.Server*' -ErrorAction Stop | Select-Object -First 1
  if ($cap.State -ne 'Installed') { Add-WindowsCapability -Online -Name $cap.Name | Out-Null; "SSH capability installed" | Out-File $log -Append -Encoding utf8 }
  Set-Service sshd -StartupType Automatic; Start-Service sshd -ErrorAction SilentlyContinue
  New-NetFirewallRule -DisplayName 'OpenSSH-SSH-Server' -Direction Inbound -Protocol TCP -LocalPort 22 -Action Allow -ErrorAction SilentlyContinue | Out-Null
  "sshd Running" | Out-File $log -Append -Encoding utf8
} catch { "SSH setup err: $($_.Exception.Message)" | Out-File $log -Append -Encoding utf8 }
$pub = 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAgK4SFMUa1/vu5STySR14dPWuFMKODVdTbab+gHpdwa legion-droid-bridge'
$adminKeys = 'C:\ProgramData\ssh\administrators_authorized_keys'
try {
  $existing = if (Test-Path $adminKeys) { Get-Content $adminKeys -Raw } else { '' }
  if ($existing -notmatch [regex]::Escape($pub)) { Add-Content -Path $adminKeys -Value $pub -Encoding ascii }
  & icacls.exe $adminKeys /inheritance:r /grant 'Administrators:F' /grant 'SYSTEM:F' | Out-Null
} catch { "admin keys err: $($_.Exception.Message)" | Out-File $log -Append -Encoding utf8 }
$u = $env:USERNAME
$sshDir = "C:\Users\$u\.ssh"; $userKeys = Join-Path $sshDir 'authorized_keys'
try {
  New-Item -ItemType Directory -Path $sshDir -Force | Out-Null
  $ue = if (Test-Path $userKeys) { Get-Content $userKeys -Raw } else { '' }
  if ($ue -notmatch [regex]::Escape($pub)) { Add-Content -Path $userKeys -Value $pub -Encoding ascii }
  & icacls.exe $sshDir /inheritance:r /grant "$($u):F" /grant 'SYSTEM:F' | Out-Null
  & icacls.exe $userKeys /inheritance:r /grant "$($u):F" /grant 'SYSTEM:F' | Out-Null
} catch { "user keys err: $($_.Exception.Message)" | Out-File $log -Append -Encoding utf8 }
Restart-Service sshd -Force -ErrorAction SilentlyContinue
try {
  Get-NetConnectionProfile | Set-NetConnectionProfile -NetworkCategory Private -ErrorAction SilentlyContinue
  Enable-NetFirewallRule -DisplayGroup 'File and Printer Sharing' -ErrorAction SilentlyContinue
  Enable-NetFirewallRule -DisplayGroup 'Network Discovery' -ErrorAction SilentlyContinue
  "network profile/discovery set" | Out-File $log -Append -Encoding utf8
} catch { "network err: $($_.Exception.Message)" | Out-File $log -Append -Encoding utf8 }
try {
  $p = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'
  New-ItemProperty -Path $p -Name AllowInsecureGuestAuth -Value 1 -PropertyType DWord -Force | Out-Null
  "AllowInsecureGuestAuth=1" | Out-File $log -Append -Encoding utf8
} catch { "guestauth err: $($_.Exception.Message)" | Out-File $log -Append -Encoding utf8 }
& cmd.exe /c 'cmdkey /add:192.168.1.115 /user:Guest /pass:""' 2>&1 | Out-File $log -Append -Encoding utf8
& cmd.exe /c 'cmdkey /add:MottoServer-7HP4MC4 /user:Guest /pass:""' 2>&1 | Out-File $log -Append -Encoding utf8
try { New-Item -ItemType Directory -Path "$env:USERPROFILE\Desktop", 'C:\Users\Public\Desktop', "$env:USERPROFILE\OneDrive\Desktop" -Force -ErrorAction SilentlyContinue | Out-Null } catch {}
try {
  $ws = New-Object -ComObject WScript.Shell
  $lnk = $ws.CreateShortcut("$env:USERPROFILE\Desktop\TOTAL.lnk")
  $lnk.TargetPath = '\\192.168.1.115\TOTAL Program Share\WinTOTAL.exe'
  $lnk.WorkingDirectory = '\\192.168.1.115\TOTAL Program Share'
  $lnk.Save()
  $pubLnk = $ws.CreateShortcut('C:\Users\Public\Desktop\TOTAL.lnk')
  $pubLnk.TargetPath = '\\192.168.1.115\TOTAL Program Share\WinTOTAL.exe'
  $pubLnk.WorkingDirectory = '\\192.168.1.115\TOTAL Program Share'
  $pubLnk.Save()
  "shortcut created" | Out-File $log -Append -Encoding utf8
} catch { "shortcut err: $($_.Exception.Message)" | Out-File $log -Append -Encoding utf8 }
try {
  $primeSrc = 'C:\Users\Public\prime-guest-credentials.ps1'
  if (Test-Path $primeSrc) {
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File C:\Users\Public\prime-guest-credentials.ps1"
    $trig = New-ScheduledTaskTrigger -AtLogOn
    Register-ScheduledTask -TaskName 'LanPrimeCredentials' -Action $action -Trigger $trig -Force | Out-Null
    "LanPrimeCredentials task registered" | Out-File $log -Append -Encoding utf8
  } else { "prime script not present, skipped task" | Out-File $log -Append -Encoding utf8 }
} catch { "prime task err: $($_.Exception.Message)" | Out-File $log -Append -Encoding utf8 }
try { $c = (Get-ChildItem -LiteralPath '\\192.168.1.115\TOTAL Program Share' -ErrorAction Stop).Count; "TOTAL share OK count=$c" | Out-File $log -Append -Encoding utf8 } catch { "TOTAL share FAIL: $($_.Exception.Message)" | Out-File $log -Append -Encoding utf8 }
"END $(Get-Date)" | Out-File $log -Append -Encoding utf8
Get-Content $log
