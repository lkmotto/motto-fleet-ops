# AGENTS.md for veeam/

## Scope
OS-image backup for Legion (192.168.1.111), mottoserver-7hp4mc4 (192.168.1.115), bsbff4-geniemotto (192.168.1.117), ms01 (192.168.1.120). Veeam Agent 13.2, Community Edition (10 workloads, $0). Covers ACLs, AppX, registry. Complements Kopia (file-level).

## Entry
`fleet-install-veeam.ps1` is the single install. It installs Veeam Agent via winget, picks repo (`D:\VeeamRepo` or `C:\VeeamRepo` on C:-only hosts), writes `~/.factory/veeam/job.json`, and tells the operator to click Configure Backup once. No headless API; GUI click is one-time.

## Retention
Legion: 14 daily, D: 836GB free, first image ~300-500GB. MottoServer: 14 daily, D: 248GB free, first image ~180-250GB. Genie: 14 daily, C: 306GB free, first image ~80-150GB. Adjust if repo fills.

## Rules
- Never commit `~/.factory/veeam/job.json`, repo data, or Veeam config with credentials.
- Kopia stays for surgical file rollback. Veeam is for OS surgery only. Do not delete Kopia.
- ms01 unreachable; do not retry until ping is healthy.
