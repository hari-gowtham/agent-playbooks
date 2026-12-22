# Phase: review-github-pr

## Goal

Review someone else's GitHub PR. Improve future reviews via the
shared comments catalog.

## Inputs

- GitHub PR number/URL + repo (from user or current checkout)
- `learnings/review/comments-catalog.yaml` + `.md` + any `learnings/review/*.md` norms

## Tools

- `gh pr view` / `gh pr diff` / `gh api` for PR + review threads (nudge install if `gh` missing)
- `scripts/append_review_learning.sh` / `scripts/commit_learning.sh` for catalog write-back
- Local `git log` / diff for verification when workspace matches the PR

## Hard rules

- Verify before approve/request-changes.
- Comment / **approve** only after verification summary and
  **yes/proceed** (harness question tool or chat wait).
- Before drafting: read `learnings/review/comments-catalog.*`.
- After review: append new lessons to the catalog when useful.

## Steps

1. Load `learnings/review/comments-catalog.yaml` + `.md`.
2. `gh pr view` / `gh pr diff` / existing review threads
   (nudge install if `gh` missing).
3. Mine existing PR review comments for recurring lessons.
4. Summarize intent, risk, test gaps.
5. Draft review using catalog themes that apply.
6. Present verification summary + proposed action.
7. On yes/proceed: `gh pr review` (comment / approve / request
   changes as agreed).
8. **Learning write-back** (same rules as review-gerrit-cr):
   sanitize → update catalog YAML+md →
   `scripts/commit_learning.sh "chore(learnings): review patterns"`
   with `source: reviewing_others`.

## Outputs

- Verification summary + proposed action (pre-ack)
- Posted review (comment/approve/request-changes) or deferral note (post-ack)
- Updated review catalog + commit result when applicable
- Request **yes/proceed** before submitting review (harness question tool or chat wait)

## Done when

Review is submitted or user defers, and learnings updated when
applicable.
