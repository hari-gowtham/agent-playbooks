# Phase: update-jira

## Goal

Update Jira only after verification (or no-code closeout); then run
full local cleanup and clear run state when the task is terminal.

## Hard rules

- **Verify everything** before writing to Jira (for code fixes).
- Show exact proposed comment/transitions/links → wait for
  yes/proceed (phase gate).
- Never paste tokens or customer data.
- Terminal outcomes always run `cleanup-local.md`, which includes
  `cleanup-worktree.md`.

## Steps

1. Verify checklist with user (code path):
   - Fix verified on target?
   - CR/PR URL correct?
   - CI status acceptable?
   - Follow-ons noted?
   Or (no-code path): setup/not-a-bug rationale agreed?
2. Draft Jira updates (comment body, links, transitions).
   For no-code: transition to **Done** (or agreed status).
3. Get yes/proceed.
4. Apply via MCP or request access / CLI.
5. On terminal outcome (**merged**, or **Done** with no code, or
   user abandons with ack):
   - `cleanup-local.md` (delete wb/git worktrees, per-issue branch,
     scratch/build paths; includes `cleanup-worktree.md`)
   - `scripts/run_state.sh set <ISSUE> status=done`
   - `scripts/run_state.sh clear <ISSUE>`

## Outputs

- What was written to Jira
- Local cleanup + whether run state was cleared

## Done when

Jira reflects agreed status, issue-scoped local artifacts cleaned,
run state handled.
