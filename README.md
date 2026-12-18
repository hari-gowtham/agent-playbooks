# Agent Playbooks

Harness-agnostic playbooks for Nutanix Flow/Atlas/Adonis bug work.

Works with Cursor, OpenCode, and Claude CLI. The playbooks and YAML
here are the source of truth; harness adapters are thin pointers.

## Quick start

1. Read `AGENTS.md` (or `CLAUDE.md` for Claude CLI).
2. Trigger with a Jira id, e.g. `Work on ENG-1234`.
3. Follow `playbooks/orchestrate-bug.md`: one phase at a time,
   **yes/proceed** between phases; ask immediately when blocked.

## Layout

- `config/` — project map and user templates
- `playbooks/` — phase playbooks + orchestrators
- `learnings/` — durable knowledge (auto-commit; secrets gitignored)
- `runs/<ISSUE>/` — parallel per-issue state
- `scripts/` — deterministic helpers, including the portable
  `do_flow.sh` Flow/Atlas build/install fallback. It uses the current
  Flow tree or `~/main`, and resolves the PC from
  `FLOW_PC_SSH_TARGET`, `FLOW_PC_IP`, or `pc.ssh_target` in the
  gitignored `config/user.local.yaml`; the `do_flow` alias is optional.
- `seeds/` — imported skill content, including `cleanup-local`
- `adapters/` — Cursor / OpenCode / Claude wrappers
- `~/agent-tmp` — scratch only (outside this repo)

## Interaction rules

- Phase gate: status update + yes/proceed
- Clarify immediately; do not guess
- MCP if available, else CLI; nudge to install missing CLIs
- No tokens or customer data in Jira/CR/PR/learnings
- PC creds only in `learnings/runtime/secrets.local.yaml` (gitignored)
- Use the `cleanup-local` skill to reconcile bugs closed/merged
  outside the agent; terminal close also runs the same local cleanup
