# Closeout: setup / not-a-bug / no code change

## Goal

When analysis shows the Jira is a **setup issue**, misconfiguration,
user error, or otherwise **does not need a code change**, stop the
code path early, tell the user clearly, mark the run **done**, and
clean up local artifacts.

## When to use

- Decision briefing / RCA concludes: no product bug, or fix is
  config/docs/ops only
- User agrees no implement / patch / verify / forge is needed

## Inputs

- RCA / triage conclusion + Jira context that the issue is setup/not-a-bug
- Run state `phase`/`status` for the no-code close

## Tools

- Jira MCP/CLI for comment + transition to Done
- `playbooks/unblock-cluster.md` if leftover blockers remain
- `playbooks/cleanup-local.md` (owns terminal worktree/branch/scratch removal) + `scripts/run_state.sh`

## Steps

1. State clearly: **setup / not-a-bug / no code change needed** and
   why (evidence from cluster, docs, config).
2. Decision briefing if helpful: options (close Jira as done,
   reclassify, still want a docs CR, etc.). Wait for user choice.
3. Run `unblock-cluster.md` if the live/setup cluster still has
   leftover blockers from the bug (stale CRs, stuck state).
4. If user agrees to close without code:
   - Skip: implement-ut, self-code-review, patch-deploy,
     verify-fix, forge-submit (unless they asked for a docs-only
     change).
   - Draft Jira comment + transition to **Done** (or agreed
     status) → yes/proceed → apply via MCP/CLI.
5. Cleanup (mandatory):
   - Follow `playbooks/cleanup-local.md` (full cleanup, including
     `cleanup-worktree.md`)
   - `scripts/run_state.sh set <ISSUE> status=done outcome=no_code_change`
   - Then `scripts/run_state.sh clear <ISSUE>` after Jira update
     succeeds (or keep state if user wants to keep notes — ask).

## Outputs

- Classification + Jira update result
- Local cleanup result (worktrees, branches, scratch/build paths,
  run state)

## Done when

User confirmed classification, Jira marked as agreed, issue-scoped
local artifacts removed, run closed.
