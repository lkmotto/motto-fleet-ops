# AGENTS.md for <topic>/

## Scope
<topic> across Legion (192.168.1.111), mottoserver-7hp4mc4 (192.168.1.115), bsbff4-geniemotto (192.168.1.117), ms01 (192.168.1.120). Describe the domain and invariants this folder owns.

## Entry
Single install/run entry: `<main-script>.ps1` or `pyproject.toml`. Keep one way to install; remove split scripts on refactor.

## Runtime (never commit)
Secrets, `pw.txt`, configs, caches, logs, and per-host `mcp.json` password values stay local. Commit only templates with placeholders.

## Rules
- Never create a new standalone repo for a fleet topic. Add `<hub>/<topic>/` with this file.
- Factory reads this file when working inside this folder. Keep it under 30 lines.
