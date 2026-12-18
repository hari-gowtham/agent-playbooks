# Phase: review-gerrit-cr

## Goal

Review someone else's nugerrit CR. Get better over time by learning
from every comment pattern.

## Hard rules

- Verify before voting.
- Post comments / **+1 / +2** only after verification summary and
  **yes/proceed**.
- Before drafting: read `learnings/review/comments-catalog.*`.
- After posting (or after a thorough review even if deferred):
  **append** new lessons to the catalog (mandatory when you saw
  useful comments — yours or existing on the change).

## Steps

1. Load `learnings/review/comments-catalog.yaml` + `.md` and any
   other `learnings/review/*` norms.
2. Load change (MCP `get_change_details` / `get_file_diff` or curl).
3. Also read existing inline/review comments on the change — treat
   strong recurring feedback as learning candidates.
4. Summarize intent, risk, test gaps.
5. Draft comments, preferring catalog themes that apply.
6. Present verification summary + proposed vote.
7. On yes/proceed: post comments and vote.
8. **Learning write-back (required when there is a lesson):**
   - Sanitize: strip tokens, hosts with creds, customer data
   - Merge into `comments-catalog.yaml` (bump `seen_count` if the
     same `id`/`theme`+`summary` already exists)
   - Add a short bullet to `comments-catalog.md`
   - `source: reviewing_others`
   - Run `scripts/commit_learning.sh "chore(learnings): review patterns"`

## Done when

Review is posted or user defers, and learnings are updated when
applicable.
