---
name: cleanup-local
description: Reconcile and clean local per-bug artifacts (run state, git/wb worktrees, branches, scratch and build files) after bugs are merged or closed. Use when the user asks to clean up local bug work, stale worktrees/runs, or when bugs may have been closed outside the agent.
---
# Cleanup local bug work

Read `~/agent-playbooks/AGENTS.md`, then follow
`~/agent-playbooks/playbooks/cleanup-local.md`.

Two modes:

- **Reconcile all** (default): scan every `runs/*/state.yaml`, find
  the matching Gerrit CR / GitHub PR, and clean only issues whose
  change is **merged** (or whose no-code/abandoned close the user
  explicitly confirms).
- **Single issue**: run the same checks for one `<ISSUE-KEY>`.

Safety:

- Never clean from Jira status alone; merged evidence or explicit
  user ack is required.
- List the exact paths/branches and get **yes/proceed** before
  deleting anything.
- Do not force-remove dirty worktrees or delete unmerged branches
  without explicit ack.
- Terminal cleanup from `orchestrate-bug.md`, `closeout-no-code.md`,
  and `update-jira.md` uses this same playbook.