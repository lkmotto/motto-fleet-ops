$ErrorActionPreference="Continue"
$log = "$env:PUBLIC\factory-guest-prime.log"
"START $(Get-Date) $(whoami)" | Out-File $log -Encoding utf8
# Purge any non-Guest creds for TOTAL server (115) and Legion fileserver (111), then save blank Guest for IP + name.
foreach ($t in @("Domain:target=192.168.1.115","Domain:target=MottoServer-7HP4MC4","Domain:target=mottoserver-7hp","Domain:target=192.168.1.111","Domain:target=Legion")) {
  $out = & cmd.exe /c "cmdkey /list" 2>&1 | Out-String
  if ($out -match [regex]::Escape($t) -and $out -notmatch 'User:\s*Guest') {
    & cmd.exe /c "cmdkey /delete:$t" 2>&1 | Out-File $log -Append -Encoding utf8
  }
}
& cmd.exe /c 'cmdkey /add:192.168.1.115 /user:Guest /pass:""' 2>&1 | Out-File $log -Append -Encoding utf8
& cmd.exe /c 'cmdkey /add:MottoServer-7HP4MC4 /user:Guest /pass:""' 2>&1 | Out-File $log -Append -Encoding utf8
& cmd.exe /c 'cmdkey /add:192.168.1.111 /user:Guest /pass:""' 2>&1 | Out-File $log -Append -Encoding utf8
& cmd.exe /c 'cmdkey /add:Legion /user:Guest /pass:""' 2>&1 | Out-File $log -Append -Encoding utf8
$p = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'
try { New-ItemProperty -Path $p -Name AllowInsecureGuestAuth -Value 1 -PropertyType DWord -Force | Out-Null } catch { "AllowInsecureGuestAuth set failed (needs admin): $($_.Exception.Message)" | Out-File $log -Append -Encoding utf8 }
foreach ($u in @('\\192.168.1.115\TOTAL Data Share','\\MottoServer-7HP4MC4\TOTAL Data Share','\\192.168.1.111\Motto-Workfiles','\\Legion\Motto-Workfiles')) {
  try { $i=Get-ChildItem -LiteralPath $u -ErrorAction Stop; "OK $u count=$($i.Count)" | Out-File $log -Append -Encoding utf8 } catch { "FAIL $u : $($_.Exception.Message)" | Out-File $log -Append -Encoding utf8 }
}
"END $(Get-Date)" | Out-File $log -Append -Encoding utf8
