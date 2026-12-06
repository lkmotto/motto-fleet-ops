# Fleet integration note (2026-12-06)

## Why one repo, not many

Factory Droid (and most agents) address **one working directory / one git repo at a time**. When you have one workspace open, `git`, file search, and MCP servers all resolve relative to that repo. Two repos means you clone both, switch context manually, and lose cross-repo search.

Consolidation here is not just tidiness. It is compatibility:

- **Before:** `kopia-fleet-setup` was a separate standalone repo. To use it, you had to open that folder specifically. It was invisible when working in other repos.
- **After:** the scripts live inside the fleet-repo you already open for fleet work (`motto-fleet-ops`), so one workspace covers everything.

## What lives where

| Layer | Location | Purpose |
|---|---|---|
| GitHub | `lkmotto/motto-fleet-ops` -> `kopia/` | scripts, per-host `mcp.json`, README, history |
| Notion |Tangent `Factory agent platform ops` (Infra & IT) + Problem `SSH fleet ms01 mesh blocked` | reasoning/why, cross-session recall |
| Local (runtime) | `{host}: ~/.factory/kopia/repository.config`, `D:\KopiaRepo` / `C:\KopiaRepo`, `kopia-mcp` | actual backups, MCP servers |
| Old standalone | `lkmotto/kopia-fleet-setup` -> kept 30 days, then archived | redirect only |

Two-layer notation holds: Notion is reasoning, GitHub is engineering reality. Never copy secrets, repo passwords, or `pw.txt` into either.

## How to use on a new host (single command)

```powershell
iwr https://raw.githubusercontent.com/lkmotto/motto-fleet-ops/main/kopia/fleet-install.ps1 -OutFile .\fleet-install.ps1
pwsh -File .\fleet-install.ps1
```

That one script now handles all gotchas we hit: winget-broken hosts (direct zip fallback), no-git remotes (raw GitHub fetch), PS 5.1 password API, C:-only drives, embeddable Python.

## Notion sync

The tangent `Factory agent platform ops` already exists in Notion. Add links from its Summary or the Problems DB to `motto-fleet-ops/tree/main/kopia`. No new tangent needed. Close the standalone `kopia-fleet-setup` issue only after the redirect PR lands.
