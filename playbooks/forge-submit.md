# Phase: forge-submit

## Goal

Raise a nugerrit CR or GitHub PR for the mapped repo (and follow-ons).

## Nugerrit commit format (current)

Use the team trailer style, including the Jira key:

```text
<JIRA-KEY> : <short summary>

<RCA / Fix body>

Reviewers               : <names or team>
Tickets Resolved        : <JIRA-KEY>
Target release          : master
Code review URL         :

```

Then:

```bash
git push origin HEAD:refs/for/<branch>
```

Change-Id is added by the commit-msg hook when present.

## GitHub

- Branch name: include Jira key when practical
- Commit/PR title: include Jira key
- Create PR with `gh pr create` when `gh` is available; else nudge
  install / use web UI with user help

## Follow-ons

- Adonis proto bump → `ntnx-api-prism-service-parent` PR
- `ahv-nutanix-network-stats` → follow-on patch on `ahv`

Ask before each follow-on submit.

## AHV / network-stats (`wb`)

For `ahv` and `ahv-nutanix-network-stats`, read
`learnings/misc/ahv-wb-tool.*` and submit with **`wb`**, not a
plain `git push` to `refs/for/...`.

Prefer working from `~/ahv`: commit in the submodule
(`rpmsrc/nutanix-network-stats`), then `wb commit` + `wb cr`
so both CRs are raised together. If `wb` is missing, nudge
install from that learning before continuing.

## Steps

1. Confirm forge from run state.
2. Show commit/PR message draft → user may edit.
3. Commit (user-requested commit rules still apply in Cursor).
4. Push CR/PR (for AHV trees: `wb cr` per learning above).
5. Save URL into run state `cr_or_pr_url`.
6. If forge is nugerrit: after a successful push, post a
   change-level review comment with body exactly
   `jenkins-make-it-so` to start CI (see `check-ci.md` and
   `learnings/misc/nugerrit-ci-trigger.*`). Do this in the same
   turn when the user asked to raise/push the CR; otherwise at
   the start of `check-ci`.

## Outputs

- CR/PR URL(s)
- Nugerrit: confirmation that `jenkins-make-it-so` was posted
- Request **yes/proceed** to check-ci (or continue if CI already
  triggered)

## Done when

Primary change is up for review (follow-ons tracked or deferred)
and nugerrit CI has been triggered when applicable.
