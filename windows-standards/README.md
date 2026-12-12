# Windows Native Standards

Adopted 2026-12-12 after live pilots on Legion (`legion\lkmot`, pwsh 7.7.1,
winget 1.30.320, 16 cores). No prior Notion tangent or GitHub issue covered
these; pilots below are the evidence. Scripts are versioned here; copies in
`~/.factory/scripts/` are cache only.

## 1. PowerShell 7 parallelism — `scripts/fleet-parallel-probe.ps1`

Pilot: 16 x `Start-Sleep 100ms` sequential = 1.77s; `ForEach-Object -Parallel
-ThrottleLimit 16` = 0.29s (**6.1x**, rerun 4.6x). `$using:` capture verified
(`10,20,30`). `Start-ThreadJob` verified (0.37s). ThreadJob 2.2.0 present.

Standard going forward:

- Fleet fan-out (host probes, preflight checks, status sweeps) MUST use
  `ForEach-Object -Parallel` with an explicit `-ThrottleLimit`, not sequential
  loops. `Start-ThreadJob` for independent long-running work; `Start-Job`
  (child process) only when process isolation is required.
- Parallel blocks do not share outer variables; capture with `$using:var`.
- Fleet pwsh scripts set `$PSNativeCommandUseErrorActionPreference = $true`
  (default is `$false`; native failures like `ssh` otherwise pass silently).

## 2. winget DSC declarative baseline — `dsc/fleet-baseline.dsc.yaml`

Pilot: `winget configure export --all` produced a 31,215-byte snapshot of
Legion and auto-installed DSC (`dsc 3.2.3`). Hand-written config
`validate` + idempotent `apply` succeeded ("Unit successfully applied" on an
already-installed package). Gotchas found: `export` does not accept
`--accept-configuration-agreements` (use `--accept-source-agreements`); the
old winget-cli schema URL is rejected, use the PowerShell/DSC `document.json`
URL in the baseline file; `test` prompts interactively (Y/N), so automation
should use `validate` + idempotent `apply`.

Standard going forward:

- New/repaired Windows host baseline = `winget configure -f
  dsc/fleet-baseline.dsc.yaml --accept-configuration-agreements`.
- Snapshot hosts with `winget configure export --all -o <host>.dsc.yaml
  --accept-source-agreements` and commit the result. This complements (does
  not replace) the Ansible baseline in `../ansible/windows-native-baseline.yml`
  (pwsh7 + long paths + DevMode over WinRM); DSC is the local, declarative
  package layer.

## 3. Sysmon + ETW diagnostics — `scripts/etw-capture.ps1`, `scripts/sysmon-install.ps1`

Pilot: `logman create trace` denied at Medium integrity; via the SYSTEM
elevation daemon (`C:\Users\lkmot\elevation-daemon\elevate.ps1`,
`nt authority\system`) capture succeeded. logman writes a split file
(`fleet-etw-test_000001.etl`, 32 KB); `tracerpt` decoded real
`Microsoft-Windows-PowerShell` provider events to CSV. Sysmon: winget is not
on the SYSTEM PATH, so install from the Sysinternals zip to
`C:\ProgramData\FleetStandards\Sysmon`; `Sysmon64.exe -accepteula -i -n`
exit 0; service **Sysmon64 Running / Automatic** verified. The Sysmon
operational log denies non-elevated reads.

Standard going forward:

- Sysmon64 (default config) is installed fleet-wide on Windows hosts via
  `scripts/sysmon-install.ps1` through the elevation daemon. A hardened
  config XML is a follow-up, not a blocker.
- Triage order for hangs/crashes: (1) `-Mode Forensics` (no elevation:
  Application Event 1000 + PowerShell logs), (2) elevated ETW
  `-Mode Capture`, (3) Sysmon Operational log (elevated) for
  process/pipe/file lineage (e.g. Appraise-It COM load failures).

## 4. Sysmon → GitHub/Notion harvest note — `scripts/sysmon-harvest.ps1` (+ commit/register)

Question raised 2026-12-12: "notate key observations" from the capped local
Sysmon log into unlimited stores. Design: GitHub (this repo, PUBLIC) holds
redacted digests long-term; Notion gets only flagged anomalies discussed in
session. Raw events never leave the host.

Pilot (Legion, ~2 h window): log grew to 34,883 records / 38 MB (cap 64 MB).
Volume was dominated by benign churn (`conhost` 2,756; `docker` 2,000+;
loopback `adb` polling) plus real signal hidden inside it: a
`wscript.exe -> powershell.exe` spawn chain and 478 connects to
`185.132.132.26:4445` (Worldstream). A raw dump would bury that signal and,
in a public repo, leak command lines (which can carry tokens). So the
harvester emits **novelty only** vs a hashed baseline:

- Novel `parent -> child` process pairs (leaf names only, no paths/users/cmdlines)
- Novel external endpoints `IP:port` (loopback/RFC1918/CGNAT 100.64/10/
  multicast/well-known-DNS-53 excluded)
- Novel hostnames (CDN/resolver noise excluded)
- Rare event IDs (anything other than 1/3/5)

Baseline (`sysmon/baseline.json`) stores SHA256 compound keys only; values
are human labels for already-public endpoints/pairs. Seed pass:
157 pairs / 945 endpoints / 210 hosts. Second pass over the same window:
**1 pair, 6 endpoints, 0 hosts** (`pwsh -> curl`, two Tailscale DERP relays,
two Azure IPs), proving steady-state digests stay tiny. Secret scan of
seed digest+baseline: clean (hits were false positives on `runtime`).

Automation: `scripts/sysmon-commit.ps1` (unelevated wrapper; harvest via
elevation daemon) + `scripts/register-sysmon-harvest.ps1` registers daily
task `FleetSysmonHarvest` (07:40). Digests land in `sysmon/digest-YYYY-MM-DD.md`.

Notion notation rule: do NOT mirror digests into Notion. Only anomalies a
human/operator flags from a digest (e.g. the 4445 endpoint, the wscript
chain) get a tangent/problem note, so Notion stays a reasoning index over
GitHub's evidence store, per repo convention.

Operational note: the elevation daemon hosts Windows PowerShell 5.1, so
`sysmon-harvest.ps1` targets 5.1+7 compatibility (no `#Requires 7.0`, no
`-AsHashtable`).
