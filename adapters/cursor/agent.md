---
name: bug-playbooks
description: >-
  Runs ~/agent-playbooks own-bug and review orchestrators with phase
  gates, learnings, and parallel run state.
---

# Bug Playbooks Agent

Follow `~/agent-playbooks/AGENTS.md` and the orchestrator playbooks
under `~/agent-playbooks/playbooks/`.

Mandatory:

- Phase yes/proceed
- Ask immediately when unclear
- MCP then CLI
- Learnings auto-write/commit (no secrets)
- After implement-ut: run **self-code-review** (prefer that agent)
  before patch-deploy
- Review flows: read/update `learnings/review/comments-catalog.*`
- State in `runs/<ISSUE>/`
- Scratch/temp files in the bug worktree's `.agent-tmp/<ISSUE>/`
  (`scratch_dir` in run state), not `/tmp`, `~/Downloads`, `$HOME`,
  or the repo root; `~/agent-tmp/<ISSUE>/` is only the no-worktree
  fallback
