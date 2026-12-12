# Windows Native Standards

Adopted 2026-12-12 after live pilots on Legion (`legion\lkmot`, pwsh 7.7.1,
winget 1.30.320, 16 cores). No prior Notion tangent or GitHub issue covered
these; pilots below are the evidence. Scripts are versioned here; copies in
`~/.factory/scripts/` are cache only.

## 1. PowerShell 7 parallelism — `scripts/fleet-parallel-probe.ps1`

Pilot: 16 x `Start-Sleep 100ms` sequential = 1.77s; `ForEach-Object -Parallel
-ThrottleLimit 16` = 0.29s (**6.1x**). `$using:` capture verified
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
