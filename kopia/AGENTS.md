# AGENTS.md for kopia/

## Scope
Self-hosted Kopia rollback across Legion (192.168.1.111), mottoserver-7hp4mc4 (192.168.1.115), bsbff4-geniemotto (192.168.1.117), ms01 (192.168.1.120). Kopia 0.23.1, AES256-GCM, one repo per host. Costs $0 license.

## Install
`fleet-install.ps1` is the single entry. Handles winget-broken hosts (direct zip), no-git remotes (raw GitHub fetch), PS 5.1 password API, C:-only drives, portable Python embed. Do not use the older split scripts for new hosts.

## Runtime (never commit)
Per host: `~/.factory/kopia/repository.config`, `pw.txt` (ACL locked), repo at `D:\KopiaRepo` or `C:\KopiaRepo`. MCP: `kopia-mcp` via stdio, `KOPIA_MCP_ALLOW_RESTORE=1`, per-host snippets in `hosts/<host>/mcp.json`.

## Rollback contract
Pre-change stop-loss: `kopia snapshot create --description "pre-change-<task>-<timestamp>"` before risky edits. Isolate via `snapshot list` + restore to an isolated folder + manifest diff.

## Rules
- Never commit `pw.txt`, `repository.config`, or cache/log dirs.
- ms01 is currently unreachable; do not retry until ping is healthy.
- Keep 30-day redirect in `kopia-fleet-setup` then archive it. You are not allowed to create a new standalone repo for a fleet topic.
