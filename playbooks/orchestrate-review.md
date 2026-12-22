# Orchestrate: review others

## Trigger

User asks to review a Gerrit CR or GitHub PR
(e.g. `Review this CR`, `Review PR #123`).

## Inputs

- CR/PR URL or change number + repo hint (from user), or current checkout when reviewing own in-flight change
- `learnings/review/comments-catalog.*` + related review norms

## Tools

- Gerrit MCP / `gh` / REST per `review-gerrit-cr.md` / `review-github-pr.md`
- `scripts/append_review_learning.sh` / `scripts/commit_learning.sh` for catalog write-back

## Hard rules

- Verify the change before any vote/approval.
- Show verification summary → wait for **yes/proceed** (harness question tool or chat wait).
- Only then post comments and +1/+2 (Gerrit) or approve (GitHub).
- No tokens or customer data in review text.
- **Always** read `learnings/review/comments-catalog.*` first.
- **Always** write back useful comment patterns after the review
  so the next review is stronger.

## Flow

1. Run `ensure-mcp.md` / `scripts/check_mcp.sh` (Gerrit/GitHub tools).
2. Identify forge from URL/repo (`nugerrit` vs GitHub).
3. Run `review-gerrit-cr.md` or `review-github-pr.md`.
4. Confirm catalog + `commit_learning.sh` ran when there was a
   lesson (including lessons mined from others' comments on the
   change).

## Outputs

- Verification summary + proposed vote/action (pre-ack)
- Posted comments/vote or deferral note + catalog update (post-ack)
- Request **yes/proceed** before posting (harness question tool or chat wait)

## Done when

User has approved (or deferred) the review action and learnings were written back when applicable.
