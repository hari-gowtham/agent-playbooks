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

## Inputs

- Mapped repo/branch/forge/workspace from `runs/<ISSUE>/state.yaml` + `config/project-map.yaml`
- Clean working tree in `workspace`/`worktree_path` with committed fix + green UTs (or user override)
- `learnings/misc/nugerrit-ci-trigger.*` for nugerrit trigger ownership (see CI trigger note below)
- For AHV: `learnings/misc/ahv-wb-tool.*` and `wb` CLI

## Tools

- `git push origin HEAD:refs/for/<branch>` (nugerrit) or `wb cr` (AHV) or `gh pr create` (GitHub)
- Gerrit REST/MCP for `jenkins-make-it-so` only when this phase owns the trigger (see below)
- `scripts/run_state.sh` to record `cr_or_pr_url` (and `ci_url` when triggering CI here)

## CI trigger ownership

CI trigger (`jenkins-make-it-so`) is **canonically owned by `check-ci.md`** — it posts the comment at the start of that phase if CI has not been triggered for the current patch set. `forge-submit` MAY post it as a convenience in the same turn where the user asked to raise/push the CR and expects CI to start immediately; otherwise defer to `check-ci` to avoid duplicate posts. Never post `jenkins-make-it-so` for GitHub. See `learnings/misc/nugerrit-ci-trigger.*`.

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
