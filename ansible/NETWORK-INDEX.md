# LAN Network Index — Motto Fleet
_Last verified: 2026-12-11 (Legion discovery sweep). Source of truth for hosts/paths below is this file + `inventory.ini`. Re-run `ansible-playbook health.yml` to re-verify; `repair.yml` restores drift._

## Hosts

| Host | LAN IP | Tailscale | SSH user | RustDesk ID | Role |
|---|---|---|---|---|---|
| legion | 192.168.1.111 (also 192.168.68.58) | 100.122.151.32 | lkmot | 225744225 | Workstation + file server, Ansible control (WSL Debian) |
| mottoserver-7hp4mc4 | 192.168.1.115 | 100.71.180.8 | MottoServer | present, ID unverified | **TOTAL server** |
| bsbff4-geniemotto | 192.168.1.117 (also 192.168.68.51) | 100.66.97.19 | genie | 295889790 | Workstation (TOTAL client) |
| desktop-mrhh2oa | 192.168.1.151 (DESKTOP-MRHH2OA, MAC 38-05-25-3B-45-EA) | — | Motto | 87770603 | Workstation (TOTAL client) — onboarded on-box 2026-12-27, TOTAL working; sshd listening on 22 (see notes below) |
| ms01 | 192.168.1.120 last known; Tailscale 100.121.97.11 offline (last seen 1d before 2026-12-11) | 100.121.97.11 | lkmot | unknown | Workstation (TOTAL client) — **OFFLINE at index time** |
| unknown .140 | 192.168.1.140 | — | — | — | SSH/22 open only, no DNS. Identify at next physical visit, then add here. |
| router/gateway | 192.168.1.254 | — | — | — | LAN gateway (ARP only) |

Tailscale tailnet also lists (offline unless noted): glkvm-1 100.110.251.53, office-projector, cbdesktop*, pr-proot, xiaomi-15-ultra. Full list: `tailscale status` on any host.

## TOTAL (a la mode) — passwordless LAN access

Server: **mottoserver-7hp4mc4 (192.168.1.115)**, policy `ForceGuest=1`, `LimitBlankPasswordUse=0`, Guest active/no password.

| Share (SMB path) | Server path | Who |
|---|---|---|
| \\\\192.168.1.115\TOTAL Data Share | C:\Users\Public\Documents\a la mode | Everyone: Change; NTFS Everyone: Full |
| \\\\192.168.1.115\TOTAL Program Share | C:\a la mode\TOTAL | Everyone: Change; NTFS Everyone: Full |
| \\\\MottoServer-7HP4MC4\TOTAL Data Share | (same, by name — also has blank Guest cred) | same |

Clients (legion, bsbff4 done; ms01 pending power-on): `AllowInsecureGuestAuth=1` + saved blank-password **Guest** credentials for both `192.168.1.115` and `MottoServer-7HP4MC4` (primed in the interactive logon session — Credential Manager cannot be saved from SSH). No other saved credentials for 192.168.1.115 may exist; wrong-user entries (lkmot/genie) break access.

## SMB file shares by host

- **legion** (`guest_servers` group — passwordless Guest like MottoServer): Motto-Workfiles, Immich (D:\Immich), ALAMode-Reports, Appraisal-Creds, TaildropShared (D:\TaildropShared) + ADMIN$/C$/D$. Policy: `ForceGuest=1`, `LimitBlankPasswordUse=0`, Guest active, `SeNetworkLogonRight` includes Everyone/Guests and `SeDenyNetworkLogonRight` empty (missing this = error 1385, shares look vanished). Shares: Everyone Full. Legion mapped drives (persistent, repair recreates): `F:` = `\\Legion\Appraisal-Creds`, `R:` = `\\Legion\ALAMode-Reports`, `W:` = `\\Legion\Motto-Workfiles`. Clients prime blank Guest for `192.168.1.111` + `Legion` and must have NO non-Guest saved creds for 111/Legion.
- **mottoserver**: TOTAL Data/Program (above), TaildropShared (D:\TaildropShared), Users (C:\Users) + ADMIN$/C$/D$
- **bsbff4**: GenieDownloads (C:\Users\genie\Downloads), TaildropShared + ADMIN$/C$

## Remote access paths (in order)

1. **LAN direct** — SMB 445, SSH 22, RDP 3389, WinRM 5986 (MottoServer HTTPS) on 192.168.1.0/24
2. **Tailscale** — 100.122.151.32 legion, 100.71.180.8 mottoserver, 100.66.97.19 bsbff4, 100.121.97.11 ms01
3. **RustDesk** — IDs in host table (desktop/UI work; legion self-hosts hbbs/hbbr)

## Services that must stay up (Ansible health enforces)

LanmanServer, LanmanWorkstation, sshd, RustDesk, Tailscale — Automatic + Running on every host. WinRM: Automatic on mottoserver (HTTPS 5986) + legion; stopped on bsbff4 (not used there).

## Run/deploy

```
# From WSL Debian on Legion (/root/.venvs/ansible):
cd /mnt/c/Users/lkmot/motto-fleet-ops/ansible
export ANSIBLE_COLLECTIONS_PATH=/root/.venvs/ansible/share/ansible/collections
ansible-playbook health.yml -i inventory.ini                # read-only verify
ansible-playbook repair.yml -i inventory.ini                 # fix drift (idempotent)
```
Monitor: scheduled task `LanHealthMonitor` on Legion every 15 min → health, auto-repair on failure, log `C:\Users\lkmot\.factory\logs\lan-monitor.log`.

## RULE (2026-12-11 lesson): no new saved network login / local auth without updating this index + Ansible first. Undocumented local auths caused the SMB/TOTAL outage (error 1385 + stale cmdkey collisions).

ms01 onboarding PENDING VERIFICATION (user confirmed 2026-12-11 evening: ms01 Wi-Fi shows OFF on modem/router; machine on Wi-Fi, currently unassociated): Ansible baseline consulted 2026-12-11 evening - inventory 192.168.1.120 / TS 100.121.97.11 both unreachable (LAN sweep found only .111/.115/.117/.140 SSH; .140 rejects fleet keys, is not ms01). If ms01 was powered on, confirm its current IP/hostname at the machine (DHCP may differ), update inventory.ini, then run: ansible-playbook health.yml --limit ms01, then repair.yml --limit ms01, then prime blank-Guest in its interactive logon (scripts/prime-guest-credentials.ps1 via at-logon task). Do not guess IP.

Polar/RustDesk attempt 2026-12-11 (user-permissioned, ms01 only): saved peer lkmot@ms01 ID 1229428023 -> public relay 'ID does not exist'; self-hosted Legion (100.122.151.32:21116/21118) -> 'Failed to connect to rendezvous server wss://100.122.151.32:21118' + ERR_EMPTY_RESPONSE on http://192.168.1.111:21118 from Polar browser. Legion hbbs/hbbr Running/listening 21115-21119 locally. ms01 Tailscale 100.121.97.11 Online, ping OK via 192.168.1.96, SSH port open but fleet key denied. UNBLOCK (local on ms01, 1 min): open RustDesk > Settings > Network: set ID server to Legion (192.168.1.111:21116) OR confirm public ID server + that RustDesk service is logged in; also add fleet SSH key: type C:\Users\lkmot\.ssh\id_ed25519.pub >> C:\ProgramData\ssh\administrators_authorized_keys (admin). Then Ansible onboarding proceeds.

UPDATE 2026-12-11 late (Polar round1 success, round2 stalled+stopped 38.4cr): ms01 hostname MS01, user ms01\\lkmot, WiFi 192.168.68.64 (Jetpack), Tailscale 100.121.97.11 Online. sshd/Tailscale/RustDesk Running Automatic. Fleet key appended+ACL-fixed in C:\\ProgramData\\ssh\\administrators_authorized_keys (Polar verified), sshd restarted - yet Legion SSH lkmot@100.121.97.11 and @192.168.68.64 still Permission denied (publickey). Hypothesis: lkmot not in Administrators -> admins file ignored. REMAINING LOCAL STEP (1 min, elevated PS on ms01): add same key line to C:\\Users\\lkmot\\.ssh\\authorized_keys, icacls restrict to lkmot:F, Restart-Service sshd; report group membership (net localgroup administrators) + sshd_config AuthorizedKeysFile/PubkeyAuthentication lines. Then Ansible: update inventory ms01 ansible_host=100.121.97.11 (Jetpack NAT - LAN IP unreachable from Legion), health->repair->prime.

UPDATE 2026-12-11 (ms01 onboarded via Polar; Jetpack = extender segment, not separate NAT):
- SSH Legion->ms01 WORKS: lkmot@100.121.97.11 (Tailscale preferred; Jetpack WiFi 192.168.68.64 also answers). Fleet key now clean in BOTH C:\ProgramData\ssh\administrators_authorized_keys and C:\Users\lkmot\.ssh\authorized_keys; lkmot IS local admin. Lesson: typing long keys via RustDesk mangles punctuation - use clipboard paste / file rewrite.
- Ansible: health 7/7 ok (services all Running/Automatic, AllowInsecureGuestAuth=1 already); repair ok (workstation skips correct). Guest server policy NOT enabled on ms01 (ForceGuest=0, Guest inactive) - correct for a client; do not enable unless it becomes a file server.
- Interactive priming: prime-guest-credentials.ps1 deployed to C:\Users\Public\ on ms01; LanPrimeCredentials at-logon task registered (Ready). SSH-session share tests deny (expected, like 117); interactive proof at ms01 next real logon.
- JETPACK TOPOLOGY: extender segment 192.168.68.0/24, gateway 192.168.68.1 MAC 30-de-4b-3e-78-5c, ms01 WiFi 192.168.68.64. Tailscale ping Legion->ms01 relays via 192.168.1.96 (extender uplink IP on main LAN). Treat .96 as extender uplink, not a host.
- MONITORING (lan-monitor.ps1, headless, alert-only for Jetpack): (1) tailscale ping 100.121.97.11 must pong; (2) SSH self-report from ms01 must show 192.168.68.64. No desktop control, no auto-changes on Jetpack segment.
UPDATE 2026-12-11 late (Genie UI fix + ms01 model):
- GENIE 117 File UI: FIXED at hive level. Interactive scheduled task in Genie's real session wrote HKCU\Network F/R/W (previously empty - the root cause), drives OK reads 5/786/39, Explorer restarted (new PID). Polar/RustDesk attempt stalled (21.55cr, stopped); SSH interactive-task route worked without desktop typing. User to eyeball File UI visually.
- MS01 Factory default model: sessionDefaultSettings.model + specModeModel = custom:muse-ember-1.1---META-0; appended missing 1.1 customModels entry (mirrors Legion); backup settings.json.bak-muse11; doppler helper present on ms01.
UPDATE 2026-12-11 night (Genie RD + UI look):
- 117 RustDesk: service Running/Automatic, 5 procs (sess0+1), --get-id 295889790 correct, key_confirmed=true, NO custom rendezvous/api fields in RustDesk.toml (PUBLIC defaults). No 211xx listeners on 117 (normal client). Polar DID connect twice via public web - path works. Intermittent "not responding" = Polar agent stalls in status loops on this desktop (3 stalls today), not RD service death. Legion self-hosted hbbs/hbbr/wssproxy all Running, 21115-21119 listening, ID 225744225 - healthy; clients still on public defaults (split-brain is the recurrent issue to converge later).
- Genie File UI visual: Polar look-only saw desktop + open PowerShell w/ stale output (F:7 - old diag text; live count 5) + 4 Home Explorer previews that would not foreground. Single explorer PID 25388 confirmed via SSH. Hive fix stands (HKCU Network F/R/W + reads OK in her session). Visual confirmation still not captured - needs a clean foreground pass (close extra Home windows first, shell:MyComputer).

## desktop-mrhh2oa onboarding lessons (2026-12-27, on-box session on DESKTOP-MRHH2OA)

- Host: DESKTOP-MRHH2OA 192.168.1.151, MAC 38-05-25-3B-45-EA, logged-on user Motto (local admin), RustDesk ID 87770603. Onboarded by a Factory session running ON that box (not remotely): committed scripts fetched verbatim from public lkmotto/motto-fleet-ops@8e11b36 into C:\Users\Public\ (no git/fleet repo on that box), run elevated as Motto. Remote Polar/RustDesk-web direct-IP to 192.168.1.151 had failed earlier (web client: ID does not exist, direct IP unsupported).
- WHY script alone failed on shares: Windows 11 required SMB signing (RequireSecuritySignature=True) blocks guest logon -> System error 3227320323 on every share connect, even authenticated. Fix that worked: Set-SmbClientConfiguration -RequireSecuritySignature False + LanmanWorkstation restart (elevated). Now baked into repair.yml for [total_clients]. Tradeoff: signing off weakens SMB security; re-enable once shares use authenticated accounts or server supports signed guest sessions.
- WHY shortcut step failed: profile Desktop folder did not exist and real Desktop is OneDrive-redirected (C:\Users\Motto\OneDrive\Desktop); Public Desktop is read-only unelevated. Fix: create Desktop folders first (now in onboard-mrhh2oa.ps1), create TOTAL.lnk elevated. Verified targets: C:\Users\Motto\Desktop, OneDrive\Desktop, C:\Users\Public\Desktop -> \\192.168.1.115\TOTAL Program Share\WinTOTAL.exe.
- Verified on-box after run: sshd Running/Automatic listening 22 (v4+v6), fleet key legion-droid-bridge in administrators_authorized_keys + user authorized_keys (3 pre-existing keys kept), Ethernet Private, AllowInsecureGuestAuth=1, blank Guest creds for 192.168.1.115/MottoServer-7HP/MottoServer-7HP4MC4/192.168.1.111/Legion, LanPrimeCredentials Ready result 0, TOTAL Program Share OK (17 items), TOTAL Data Share OK (3), \\Legion\Motto-Workfiles OK (47; by-IP 192.168.1.111 still fails), WinTOTAL PID 4880 Responding (SafeStart window title blank).
- Logs on box: C:\Users\Public\mrhh2oa-onboard.log (its TOTAL-share FAIL line is pre-signing-fix state; same check passed immediately after), onboard-launch-status.txt, factory-guest-prime.log.
- Elevation note: elevated child processes launched from that session died when the launching shell exited; running the wrapper with -Wait in a single call kept it alive. UAC consent on secure desktop was required.
- RustDesk ID read via OCR screenshot (87770603); --get-id returned nothing, no id= in TOML. Legion peer 225744225 is Legion itself, not this box.
- Legion-side caveat 2026-12-28: Legion Ethernet fell to 169.254 (DHCP lost 192.168.1.66), routes via Wi-Fi 192.168.68.57; 192.168.1.151 ping/22/445 still timeout from Legion AND from mottoserver (Test-NetConnection False) despite on-box sshd listening. Suspect AP/client isolation or routed-segment drop between 68/22 and 1/24, or host firewall scope. \\Legion\Motto-Workfiles by name works from MRHH2OA, by-IP does not - same pattern. Fix Legion Ethernet DHCP / check switch/AP isolation, then run ansible health --limit desktop-mrhh2oa.
## Add a host
Add a line under [fleet_ssh] in inventory.ini (+ groups), add its row above, run health, then repair.

## Windows native baseline (2026-12-12)
- Playbook: nsible/windows-native-baseline.yml (idempotent, stub-aware). Installs PowerShell 7 (winget, falls back to official MSI 7.5.4 when winget will not launch over SSH), sets LongPathsEnabled=1, AllowDevelopmentWithoutDevLicense=1, AllowAllTrustedApps=1.
- Fleet state: ms01 PowerShell 7.7.1 (winget) + DevMode/long paths; mottoserver 7.7.1 (winget); bsbff4 7.5.4 (MSI fallback; winget present but unlaunchable from SSH sessions); legion 7.5.4 (MSI; WindowsApps pwsh stub shadowed - real binary in Program Files\PowerShell\7).
- Run from WSL Debian control node with ANSIBLE_COLLECTIONS_PATH=/root/.venvs/ansible/share/ansible/collections (ansible.cfg ignored over /mnt/c). Legion self-target is unreachable from its own WSL (192.168.1.111:22 refused); apply legion changes over direct SSH.
- WinRM (mottoserver_winrm:5986) tested 2026-12-12: firewall/transport reachable, auth fails (basic requires password, none in vault). SSH remains the fleet transport.
- ms01 enrolled in [guest_servers] 2026-12-12; repair.yml now enforces ForceGuest=1/LimitBlankPasswordUse=0/Guest active there (verified by health.yml). repair.yml Report task hardened for --check (default [] guard).
- Sandbox enabled on ms01 (Containers-DisposableClientVM, RestartNeeded=true); usable after reboot. Not available on legion (Windows 11 Home).
