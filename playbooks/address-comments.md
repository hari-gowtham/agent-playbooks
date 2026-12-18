# Phase: address-comments

## Goal

Handle review comments on your CR/PR with an options briefing, then
learn from them so future reviews improve.

## Entry

- From `orchestrate-bug`: reuse `runs/<ISSUE>/state.yaml`, the mapped
  workspace, and `cr_or_pr_url`; skip bootstrap items already done.
- Standalone: complete **Bootstrap** before reading or acting on
  comments.

## Hard rules

- **Bootstrap/map first when standalone.**
- **Decision briefing → user chooses → then proceed.** Do not silently
  push fixes.

## Bootstrap

1. Read `AGENTS.md`, `config/project-map.yaml`, optional
   `config/project-map.local.yaml`, optional `config/user.local.yaml`,
   and relevant `learnings/`.
2. Resolve the CR/PR URL and issue key from the user or current
   checkout; **ask** if either is missing or ambiguous.
3. Create or load run state, then record the target:
   ```bash
   scripts/run_state.sh init <ISSUE>
   scripts/run_state.sh set <ISSUE> cr_or_pr_url=<url> phase=address-comments
   ```
4. Run `playbooks/ensure-mcp.md` / `scripts/check_mcp.sh`; check
   required CLIs with `scripts/check_cli.sh`. Nudge and offer setup
   when tools are missing.
5. Map component, repo, branch, forge, runtime, and workspace with
   `playbooks/map-repo-runtime.md`. Use CR/PR metadata plus Jira/user
   context in place of a triage summary. If state already has a
   mapping, verify it instead of redoing it. Skip its bug-specific
   worktree step and root-cause handoff; return here after mapping.
6. For an existing CR/PR, reuse its branch/worktree; **do not create a
   fresh bug branch from the base**. If no worktree exists, create one
   for the CR/PR branch. If the work is code-only and needs no runtime,
   record that instead of blocking.
7. Confirm the mapping, then continue to Steps.

## Steps

1. Fetch comments (Gerrit MCP/`gh api`/UI).
2. Load `learnings/review/comments-catalog.*` for context.
3. Pull design context from Confluence/code if a comment debates
   approach; **ask** the user if context is missing.
4. Group into: must-fix, clarify, optional.
5. **Decision briefing** (`decision-briefing.md`):
   - Gist: what the change does today / what reviewers asked
   - How proposed responses would change the code
   - Options per thread or overall (accept as-is, alternate fix,
     push back with rationale, defer)
   - Pros/cons/risk for each
6. Wait for explicit ack / chosen options.
7. Implement in the mapped workspace, test as needed (UTs green when
   code changed), push new patch set / commits.
8. Reply on threads where appropriate (no secrets).
9. **Learning write-back (mandatory for actionable comments):**
   - For each distinct lesson from reviewers, append/merge into
     `learnings/review/comments-catalog.yaml` + `.md`
   - `source: addressing_own`
   - Sanitize aggressively
   - `scripts/commit_learning.sh "chore(learnings): review patterns from CR"`
10. Loop until reviewers are satisfied or user pauses.

## Outputs

- Bootstrap/mapping summary when run standalone
- Options briefing (pre-ack) then results (post-ack)
- Updated review catalog
- Request **yes/proceed** to update-jira when review is clear enough,
  or stay in loop

## Done when

User says comments are addressed enough to move on.
