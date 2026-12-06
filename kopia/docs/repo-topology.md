# Which GitHub topology: new repo vs subfolder vs branch

All three work. The difference is what Factory and Agents.md can see in one workspace.

## Option comparison

|  | New repo | Subfolder in hub repo | Branch in hub repo |
|---|---|---|---|
| Factory workspace | 1 repo at a time. Must `git clone` both and switch. | 1 workspace covers all topics. `ls kopia/` just works. | 1 clone, `git checkout topic/kopia`. Easy to forget you're on a branch. |
| AGENTS.md | Root only. Duplicated instructions across repos. | Root + per-subfolder `AGENTS.md`. Agent reads both. Narrowed by topic. | Root only, branch-specific AGENTS.md is easy to overwrite on merge. |
| Search | `gh search code` across repos needs `--repo` or global search. | One `Grep` covers all. | Only current branch searched. |
| History | Separate histories, no shared blame. | `git log --follow path` tracks moves. | Branch histories diverge, then need merge. |
| Versioning | Independent releases. | Single release train. `kopia` + `provisioner` ship together. | Same as subfolder but with merge pain. |
| When to use | Different maintainers, different deploy cadence, different access. | Same team, same deploy, topics < ~10. **Best for us.** | Ephemeral work-in-progress. Use for drafts, not permanent homes. |

**Verdict: subfolder, not branch, not new repo.** Branch is for short-lived experiments. Permanent topics belong in `hub-repo/<topic>/`.

## How AGENTS.md narrows by topic

```
motto-fleet-ops/
  AGENTS.md            # root: build/test/deploy for the whole repo
  kopia/
    AGENTS.md          # topic scope: Legion/motto/genie/ms01, D:\KopiaRepo, fleet-install.ps1 entry
    fleet-install.ps1
    hosts/
  provisioner/
    AGENTS.md          # topic scope: Doppler -> GitHub Actions secrets
```

Factory reads root + the closest AGENTS.md. You get narrowing without splitting repos.

## What "one repo at a time" actually means

It is a prompt-context limit, not a GitHub limit. GitHub can hold 100 repos. Factory can only open one working directory per session cleanly. That is why consolidation matters more than Github-side organization.

Patterns from your own history:

- `motto-fleet-ops` already merged `motto-fleet-provisioner` + `motto-fleet-burn-rate-tracker` into `provisioner/` + `burn-rate/`. That is the exact precedent.
- `motto-skill-registry` absorbed `motto-skills` + `factory-configs`.
- Archived repos stay as redirects, not homes.

## Proposed hub layout

Keep `motto-fleet-ops` as the **fleet hub** for anything host/factory-related:

```
motto-fleet-ops/
  AGENTS.md
  kopia/               # this Kopia work
  provisioner/         # existing
  burn-rate/           # existing
  docs/networking/     # SSH mesh, ms01 fix, Tailscale notes
```

Keep `factory-session-sync` as the **session hub** (digests + issues + Projects board). It is already the PM pair to Notion `Workstreams & Tangents`. Do not put fleet tooling in it; it is for session knowledge.

Do not create `kopia-fleet-setup` as a permanent second hub. Turn it into a 30-day redirect that archives.
