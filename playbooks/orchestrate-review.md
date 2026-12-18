# Orchestrate: review others

## Trigger

User asks to review a Gerrit CR or GitHub PR
(e.g. `Review this CR`, `Review PR #123`).

## Hard rules

- Verify the change before any vote/approval.
- Show verification summary → wait for **yes/proceed**.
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
