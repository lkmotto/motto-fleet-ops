# Kopia (self-hosted rollback)

Versioned desktop rollback across the Motto fleet. Self-hosted filesystem repositories per host, with automated pre-change snapshots and Factory MCP wiring. Costs $0 license; only disk you already own.

## Design

- Each host gets its own Kopia repository on a separate drive (never C: when source is C:).
- Pre-change stop-loss: `snapshot create --description "pre-change-<task>-<timestamp>"` before any risky edit.
- Isolate: `snapshot list`, restore to an isolated folder, diff manifests to find changed files.
- MCP: `devpoole2907/kopia-mcp` wraps the CLI for Factory agents (`KOPIA_MCP_ALLOW_RESTORE=1`).

## Files

- `fleet-install.ps1` — single entry: installs Kopia, creates repo + policy + init snapshot, installs `kopia-mcp`. Handles winget-broken hosts, no-git remotes, PS 5.1 password API, C:-only drives, portable Python.
- `kopia-rollback.ps1` — CLI wrapper (pre-change / list / status).
- `hosts/<host>/mcp.json` — per-host Factory MCP snippet.
- `docs/consolidation.md` — why this lives in `motto-fleet-ops` (single-repo Factory constraint).

## Fleet status (2026-12-06)

| Host | IP | User | Kopia | MCP |
|---|---|---|---|---|
| Legion (local) | 192.168.1.111 | lkmot | 0.23.1, `D:\KopiaRepo`, 9.9GB init snapshot verified + restore test | wired in `~/.factory/mcp.json` as `kopia` |
| mottoserver-7hp4mc4 | 192.168.1.115 | MottoServer | live | live |
| bsbff4-geniemotto | 192.168.1.117 | genie | live | live |
| ms01 | 192.168.1.120 | lkmot | unreachable (ping timeout 2026-12-06) | — |

## Install on a Windows host

```powershell
iwr https://raw.githubusercontent.com/lkmotto/motto-fleet-ops/main/kopia/fleet-install.ps1 -OutFile .\fleet-install.ps1
pwsh -File .\fleet-install.ps1
# merge printed JSON into ~/.factory/mcp.json (kopia server entry)
```

Password lives only in `~/.factory/kopia/pw.txt` (ACL locked). Never commit it.
