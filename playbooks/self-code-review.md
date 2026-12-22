# Phase: self-code-review

## Goal

After implement-ut, review **our own** diff before patch/forge.
Use accumulated review learnings so the bar keeps rising.

## Who runs this

Prefer the dedicated **self-code-review** agent (isolated context).
If no subagent is available, the main agent follows this playbook
anyway.

## Inputs

- Diff from implement-ut (files changed) + run state `workspace`/`worktree_path`/`branch`
- `learnings/review/comments-catalog.yaml` + `.md`
- Any `learnings/review/*.md` norms
- Mapped repo / coding standards from workspace rules

## Tools

- `git diff` / `git diff origin/<base_branch>` in `workspace` for the change under review
- `scripts/commit_learning.sh` for catalog write-back after new patterns
- Subagent `self-code-review` when available (same Inputs/Tools contract)

## Hard rules

- Do not push, patch, or update Jira in this phase.
- No tokens or customer data in findings or learnings.
- Show findings → wait for **yes/proceed** before patch-deploy.
- If findings require code changes: return to implement-ut (or fix
  inline with user ack), then re-run this phase.

## Steps

1. Load review learnings (`comments-catalog` + review norms).
2. Load `learnings/misc/coding-standards.*`.
3. Confirm `implement-ut` left local UTs **green** (or documented
   override); if unclear, re-run UTs before approving LGTM.
4. Collect the uncommitted / branch diff for this issue.
5. Review against:
   - Prior comment patterns (themes that reviewers hit us on)
   - Correctness / edge cases / error paths
   - Tests coverage for the change
   - Style from coding-standards (≤80 cols, no trailing WS,
     Python f-string logs)
   - API / concurrency / security as applicable
6. Produce a structured report:
   - Blockers (must fix)
   - Suggestions (optional)
   - LGTM notes
7. For each new recurring lesson, append to
   `learnings/review/comments-catalog.yaml` + update `.md`, then
   `scripts/commit_learning.sh "chore(learnings): self-review patterns"`.
8. If blockers exist: propose fixes; after user ack, fix, **re-run
   UTs until green**, then re-review.
9. Update run state: `phase=self-code-review`.

## Outputs

- Self-review report
- Updated learnings (if any)
- Request **yes/proceed** to patch-deploy (only if no open blockers,
  or user overrides)

## Done when

User accepts the self-review outcome.
