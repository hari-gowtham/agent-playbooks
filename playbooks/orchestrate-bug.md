# Orchestrate: own-bug track

## Trigger

User provides a Jira id or asks to work a bug
(e.g. `Work on ENG-1234`).

## Hard rules

- One phase at a time.
- After each phase: status (done / concluded / next) → wait for
  **yes/proceed** — ask explicitly and block until user answers. Use your harness's question tool when available (OpenCode: `question`, Claude: `AskQuestion`, Cursor: chat ask) — otherwise wait for free-text `yes`/`proceed` in chat. Never invent a tool name. No silent auto-continue.
- Ask immediately when blocked (same harness question/chat mechanism); never guess.
- Persist state in `runs/<ISSUE>/` via `scripts/run_state.sh`.
- Scratch/temp files/scripts/downloads only in the bug worktree's
  `.agent-tmp/<ISSUE>/` (`scratch_dir` in run state). Set
  `TMPDIR=<scratch_dir>` so tools do not write to `/tmp`. Use
  `~/agent-tmp/<ISSUE>/` only when no worktree exists.
- No tokens or customer data in outputs.
- At planning forks use `decision-briefing.md`: gist of what exists,
  how the fix would change it, and **options** so the user chooses.
  Use Confluence/Jira/code for context; ask if missing.
- Live repro cluster: get user access, then
  `live-cluster-readonly.md` (read-only logs/status) before
  mutating the cluster.
- Setup / not-a-bug / no code change → `closeout-no-code.md`
  (mark done, skip implement/patch/verify/forge, full local cleanup).
- On any terminal done: `cleanup-local.md` (includes
  `cleanup-worktree.md`) then clear run state.
- UT and cluster verify loops: `fix-iterate.md` (repeat until
  success; stuck same issue → ask user; new issue → inform and
  continue).

## Phase order

1. `triage-jira.md`
2. `map-repo-runtime.md`
3. `root-cause.md` — build an evidence-backed RCA from Jira, code,
   and available logs. If multiple hypotheses remain, present them all
   and let the user select which one to pursue; then define a targeted
   repro to confirm or refute it.
   - If no code change needed → `unblock-cluster.md` (if
     needed) then `closeout-no-code.md` (end)
4. `reproduce.md` — use the RCA to drive a targeted **end-to-end**
   repro (or instrumented equivalent for race/timing). A contradicting
   repro loops back to `root-cause.md`. Logs-only/no-repro with a noted
   gap is allowed only on explicit user accept.
5. `unblock-cluster.md` (post-RCA/repro: show leftover blockers +
   exact cleanup plan → wait for user approve/modify/skip →
   act only on that feedback)
6. `implement-ut.md` (UT loop until green)
7. `self-code-review.md` (prefer **self-code-review** agent;
   uses `learnings/review/`; fix blockers then re-run)
8. `patch-deploy.md` + `verify-fix.md` — **prefer end-to-end** verify; if RCA + repro were solid (or the repro gap was explicitly accepted) and live is unavailable, **RCA-based verification** is acceptable with a noted gap (iterate until works)
9. `forge-submit.md` (nugerrit: post `jenkins-make-it-so`
   after push to start CI)
10. `check-ci.md` (trigger CI if missing; track build link)
11. `address-comments.md` (loop until clean; write review learnings)
12. `update-jira.md` (verify everything first)
13. Terminal: `cleanup-local.md` (full local cleanup, including
    `cleanup-worktree.md`) → `scripts/run_state.sh clear <ISSUE>`

## Start

```bash
~/agent-playbooks/scripts/run_state.sh init <ISSUE-KEY>
~/agent-playbooks/scripts/check_cli.sh git ssh curl gh || true
~/agent-playbooks/scripts/check_mcp.sh || true
```

Run `ensure-mcp.md` if needed MCPs are missing (nudge + offer
install via `seeds/mcp-*-setup/`).

Then open phase 1.

## Phase gates (extra)

- After `root-cause`: RCA must be evidence-backed. If multiple
  hypotheses remain, the user must select which one to pursue. The
  selected RCA must make a concrete prediction of trigger → code path →
  symptom (or instrumentation) before reproduce.
- After `reproduce`: end-to-end evidence (or instrumented equivalent) is
  expected to confirm the RCA before coding. A contradicting repro loops
  back to `root-cause`; continuing without repro requires an explicit
  user-accepted gap.
- After `implement-ut`: local UTs must be **green** before
  self-code-review (unless explicit override after failure).
- Decision briefings required before: heavy repro, implementation,
  and address-comments (see `decision-briefing.md`).
- Worktrees and issue-scoped local artifacts must be removed when
  the task is done (merged or no-code close), using
  `cleanup-local.md`.
