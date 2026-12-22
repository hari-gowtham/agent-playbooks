# Phase: implement-ut

## Goal

Implement the **user-chosen** fix option, build, and **prove unit
tests pass locally** before any later phase.

## Inputs

- RCA + repro result (or explicit user-accepted repro gap) + mapped
  workspace + chosen option from decision briefing
- `learnings/build/flow-style.*` (and repo-specific build learnings)
- `learnings/misc/coding-standards.*`
- `playbooks/decision-briefing.md`
- `playbooks/fix-iterate.md`

## Hard gate

**Unit tests must succeed** before requesting yes/proceed to
self-code-review. Follow the UT loop in `fix-iterate.md`:
fail → fix → re-run until green. Do **not** advance on red tests
unless the user explicitly overrides **after** seeing the failure.

## Steps

1. Confirm the chosen fix option from the prior briefing. If the
   approach shifted, re-brief with options and wait for ack.
2. If this issue was classified as setup / no code change, do **not**
   implement — use `closeout-no-code.md` instead.
3. Read `learnings/build/flow-style.*` and any
   `learnings/build/<repo>.*`.
4. Read `learnings/misc/coding-standards.*`.
   For `ahv` / `ahv-nutanix-network-stats`, also read
   `learnings/misc/ahv-wb-tool.*` and implement via `wb`
   work branches / submodule checkout. Record `worktree_path` /
   `wb_work_name` in run state when created.
   Verify isolated worktree if available (do not dirty primary) — worktree is canonically owned by `map-repo-runtime`/`create-worktree`:
    - Read `runs/<ISSUE>/state.yaml` (`workspace`, `worktree_path`,
      `scratch_dir`).
    - Only if `worktree_path` is empty and repo supports `git worktree`:
      **try** to create it now (see `playbooks/create-worktree.md` or
      `map-repo-runtime.md:8`); on success update state and continue
      in the worktree, on failure ask user and fall back to primary
      with a note. Do not recreate when `worktree_path` is already set.
5. If no build learning fits: inspect Makefile/README/`pom.xml`,
   propose commands; after success write learning +
   `scripts/commit_learning.sh`.
6. For Flow/Atlas/IDF (the resolved `main` checkout / xgear trees):
   - build: `xgear make -j12` only
   - test: `xgear make test ARGS="-V -R <testcase>"` only
7. Before editing: short refresh of the briefing gist —
   what exists vs what we will change (files/behavior).
8. Implement the fix in the mapped `workspace` (the worktree at
   `worktree_path` when available; otherwise the primary checkout).
   Keep all temporary files/scripts/downloads under the run's
   `scratch_dir`, never in the source tree itself.
9. Enforce ≤80 cols, no trailing whitespace, Python f-string logs.
10. **UT loop** (`fix-iterate.md`): run → on fail fix → re-run
    until success. Same failure stuck → ask user. New failure after
    a fix → inform user and continue.
11. Record test command + pass evidence in run notes /
    `<scratch_dir>/ut.log` (no secrets).
12. Next phase: **self-code-review** (prefer that agent).

## Outputs

- Files changed (tied to the chosen option)
- UT command(s) and **pass** (or user override) evidence
- Request **yes/proceed** to self-code-review **only if** tests
  passed or override was explicit

## Done when

Local UTs succeeded (or explicit user override after failure).
