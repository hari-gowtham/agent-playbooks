# Phase: check-ci

## Goal

Trigger CI when needed, then track status from the build link on
the CR/PR — do not invent a CI product.

## Inputs

- `cr_or_pr_url` + `forge`/`branch` from `runs/<ISSUE>/state.yaml` (set by `forge-submit`)
- `learnings/misc/nugerrit-ci-trigger.*` for Gerrit REST path/auth
- CI/build link posted on the change (Jenkins / GitHub Checks)

## Tools

- Gerrit REST/MCP `POST /changes/<id>/revisions/current/review` with `{"message":"jenkins-make-it-so"}` (nugerrit only)
- `gh pr view` / `gh pr checks` for GitHub; otherwise follow linked build system
- `scripts/run_state.sh` to record `ci_url`

## Nugerrit CI trigger (canonical owner)

`check-ci` **owns** the `jenkins-make-it-so` trigger. `forge-submit` may have already posted it as a convenience in the push turn; this phase ensures it is posted exactly once per patch set if it hasn't been. Canonical flow:

For **nugerrit** changes, CI is started by posting a change-level
review comment whose body is exactly:

```text
jenkins-make-it-so
```

Do this via Gerrit REST (preferred) or MCP equivalent:

```bash
# POST /changes/<id>/revisions/current/review
# body: {"message": "jenkins-make-it-so"}
```

Auth: nugerrit HTTP basic credentials from the Gerrit MCP config
(never print tokens). See `learnings/misc/nugerrit-ci-trigger.*`.

- At phase start, check if `jenkins-make-it-so` is already present for the current patch set; post only if missing.
- After posting, confirm the message appears on the change before waiting on results.
- GitHub PRs: use the repo’s normal check trigger (`gh` / UI);
  do **not** post `jenkins-make-it-so` there.

## Steps

1. Open/fetch the Gerrit change or GitHub PR.
2. If forge is nugerrit and CI has not been triggered for this
   patch set: post `jenkins-make-it-so`, then proceed.
3. Locate the CI/build link posted on the change.
4. Record `ci_url` in run state.
5. Report status (pass/fail/running). If failing, summarize logs
   without pasting secrets.
6. If fail: propose fix path; may return to implement-ut after
   yes/proceed.

## Tools

- Gerrit MCP/API or UI (`jenkins-make-it-so` comment)
- `gh pr view` / `gh pr checks` when links are GitHub Actions;
  otherwise follow the linked system

## Outputs

- Confirmation that CI was triggered (nugerrit comment posted)
- CI status + link
- Request **yes/proceed** to address-comments (or back to fix)

## Done when

CI has been triggered (nugerrit) or already running, status is
known, and next action agreed.
