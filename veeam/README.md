# Superseded — do not use

Veeam was removed 2026-12-06. Reason: standalone Agent job creation is GUI-only, and MCP controls only VBR-managed deployments (needs a VBR server), which is heavier than warranted for 3-4 desktops.

**Current stack:** Kopia (file-level, MCP) + System Restore (OS-level, `Checkpoint-Computer`).

This folder is kept for posterity. New OS-image needs go in a new topic under `docs/topics/` if they become scriptable (e.g. VBR-managed, Macrium, or nuclear `dism.exe /Online /Cleanup-Image`).
