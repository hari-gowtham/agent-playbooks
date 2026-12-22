# Phase: root-cause

## Goal

Find the likely root cause with searchable evidence from Jira, code,
and available logs, then define a targeted repro to confirm or refute
it. Brief the user on fix options before coding. If the evidence is
insufficient to single out one hypothesis, present all plausible
hypotheses and let the user select which one to pursue. The RCA is a
working hypothesis until the reproduce phase tests the causal chain
(trigger → code path → symptom), or the user explicitly accepts a
no-repro gap.

## Inputs

- Triage + mapping + Jira/live-cluster/log evidence (if any)
- Workspace at mapped path/branch
- `playbooks/decision-briefing.md`

## Tools

- Local code search first (`rg`, `git grep`, `git log`) in the mapped
  workspace and component branch — see `playbooks/code-search.md`
- MCP Sourcegraph fallback (`keyword_search`, `nls_search`,
  `commit_search`, `find_references`, …) only when local search has no
  useful hit or the repo is not cloned locally
- Confluence for design/intent when the bug touches a subsystem

## Steps

1. If a live repro cluster is available and not yet inspected,
   follow `live-cluster-readonly.md` (user access + read-only
   logs/status) before deep coding assumptions.
2. Search for symbols/errors from Jira, available logs, and cluster
   evidence (including anything already under the run's
   `<scratch_dir>`).
3. Follow `playbooks/code-search.md`: search the mapped local
   branch/clone first. For `main`, search the component branch even if
   another branch is checked out (`git -C <main_path> grep ... <branch>`),
   then other mapped local clones. Use Sourcegraph only when those
   local searches have no useful hit or the code is not cloned locally.
4. Check prior fixes in local git history first; use Sourcegraph
   commit/diff search only if not found locally or cross-repo history is
   needed.
5. Pull Confluence/design context if helpful; **ask** if missing.
6. Form a working RCA hypothesis; identify files to change. If the
   logs and other evidence are insufficient to single one out, enumerate
   **all plausible hypotheses**, with supporting/contradicting evidence
   and unknowns for each. Do not silently pick one.
7. If multiple hypotheses remain, use `decision-briefing.md` to present
   them and ask the user which one to pursue (or whether to gather more
   evidence first). Wait for the user's selection.
8. For the selected hypothesis, derive a concrete **repro prediction**:
   trigger → code path → symptom, plus the evidence that would confirm or
   refute it. For race/timing, identify minimal instrumentation that makes
   the prediction testable.
9. If about to change a shared API, check references first.
10. Write short RCA in run notes / `<scratch_dir>/rca.md` including:
    all hypotheses considered, the user-selected hypothesis and why,
    evidence chain from Jira/logs/code, files/code paths, and the repro
    prediction / instrumentation that will test it.
11. Classify: **product bug needing code** vs **setup / not-a-bug /
    no code change**. Tell the user clearly either way.
12. **Decision briefing** (`decision-briefing.md`):
    - Gist: what the code/system does today
    - How each option would change it for this Jira
    - Options (code fix variants, or close as setup/docs/ops)
    - Wait for the user to choose; note that a contradicting repro may
      require revisiting the RCA and options.
13. If chosen path is no code change → run `unblock-cluster.md` if
    needed, then `closeout-no-code.md` (skip implement/patch/verify/forge).
14. Else proceed to `reproduce.md` with the RCA and chosen repro
    direction.

## Outputs

- RCA summary, all hypotheses considered, user-selected hypothesis,
  targeted repro prediction, classification, options briefing
- Flag whether live/setup cluster may still be blocked by
  leftovers (feeds `unblock-cluster.md`)
- Request **yes/proceed** to reproduce **or** closeout-no-code

## Done when

User has selected the hypothesis to pursue (when multiple were
plausible), accepted an RCA direction / classification, and approved
the plan to test it via end-to-end repro (or agreed instrumentation for
race/timing). Request **yes/proceed** (harness question tool or chat wait) to reproduce
(or closeout-no-code).
