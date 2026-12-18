# Phase: update-jira

## Goal

Update Jira only after verification (or no-code closeout); then
cleanup worktrees and clear run state when the task is terminal.

## Hard rules

- **Verify everything** before writing to Jira (for code fixes).
- Show exact proposed comment/transitions/links → wait for
  yes/proceed (phase gate).
- Never paste tokens or customer data.
- Terminal outcomes always run `cleanup-worktree.md`.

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
   - `cleanup-worktree.md` (delete wb/git worktrees for this issue)
   - `scripts/run_state.sh set <ISSUE> status=done`
   - `scripts/run_state.sh clear <ISSUE>`

## Outputs

- What was written to Jira
- Worktree cleanup + whether run state was cleared

## Done when

Jira reflects agreed status, worktrees cleaned, run state handled.
