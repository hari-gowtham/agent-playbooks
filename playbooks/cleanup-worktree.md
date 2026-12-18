# Cleanup worktrees / scratch for an issue

Low-level worktree/`wb` removal reference. For full per-issue cleanup
(merged check, run state, branches, scratch/build dirs), use
`playbooks/cleanup-local.md` — the `cleanup-local` skill and terminal
bug closeout both use it.

## Goal

When a task is **done** (merged, or closed as no-code / setup),
delete any worktrees or issue-scoped work dirs created for it.

## Hard rule

**Always clean up on terminal outcomes** (merged, no-code close,
abandoned with user ack). Do not leave orphan `wb` / git worktrees.
Terminal flows must run `cleanup-local.md`, which includes this step.

## Discover what to remove

1. Read `runs/<ISSUE>/state.yaml` for `worktree_path`, `workspace`,
   `scratch_dir`, `wb_work_name`, `notes`.
2. Common patterns:
   - AHV: `wb create work/<JIRA-KEY>` under `~/ahv` → remove that
     work entry (prefer `wb` remove/delete if documented; else
     `git worktree list` + `git worktree remove` after confirm).
   - Plain git: `git worktree list` for paths containing the Jira
     key.
   - Scratch: `<worktree_path>/.agent-tmp/<ISSUE>/` (removed with
     the worktree) and the no-worktree fallback
     `~/agent-tmp/<ISSUE>/`.

## Steps

1. List candidates to the user (paths).
2. On yes/proceed, remove them.
3. Confirm with `git worktree list` / `wb` status that they are gone.
4. Record cleanup in the final status update.

## If cleanup fails

Ask the user; do not force-remove dirty worktrees without ack.
Offer: stash/commit leftover changes, or leave path listed.
