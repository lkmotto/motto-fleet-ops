# Veeam (OS-image layer)

Veeam Agent for the Motto fleet. $0 Community Edition. Covers Windows identity: ACLs, AppX registration, registry. Pair with Kopia (file-level) + System Restore (short OS hop).

## Install

```powershell
iwr https://raw.githubusercontent.com/lkmotto/motto-fleet-ops/main/veeam/fleet-install-veeam.ps1 -OutFile .\fleet-install-veeam.ps1
pwsh -File .\fleet-install-veeam.ps1
# Then: Veeam Agent > Configure Backup > Entire Computer > D:\VeeamRepo (or C:\VeeamRepo) > Create
```

## Fleet status (2026-12-06)

| Host | IP | Veeam Agent | Repo | Image |
|---|---|---|---|---|
| Legion | 192.168.1.111 | 13.2.0.151 installed, service running | `D:\VeeamRepo` (836GB free) | job pending GUI click |
| mottoserver | 192.168.1.115 | pending | `D:\VeeamRepo` | pending |
| genie | 192.168.1.117 | pending | `C:\VeeamRepo` | pending |
| ms01 | 192.168.1.120 | unreachable | — | — |
