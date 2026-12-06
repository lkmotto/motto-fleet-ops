# Topics

Each subfolder in this hub is a **topic**. Copy the template to start one:

```powershell
Copy-Item docs/topics/AGENTS.template.md <topic>/AGENTS.md
# create <topic>/README.md with fleet status table
```

Rules: one entry script, runtime secrets never committed, `hosts/<host>/` for per-host config, `docs/` for design notes. Factory reads root `AGENTS.md` plus the closest topic `AGENTS.md` automatically.
