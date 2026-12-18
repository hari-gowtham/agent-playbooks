# Phase: unblock-cluster (post-RCA)

## Goal

After RCA, check whether the **live repro / lab cluster** is still
blocked by leftover state from the bug. **Always ask the user
before any mutation**: show what is wrong, what you will do, and
act only according to their feedback.

## When

- After `reproduce.md` on the code-fix path, or after `root-cause.md`
  on the no-code path, when a live cluster was used (or Jira still shows
  leftover impact on a shared setup).
- Also during `closeout-no-code.md` if setup residue remains and
  the user still needs the cluster usable.
- Skip (after telling the user) when there is no live cluster, or
  leftovers are already gone / intentionally kept for verify.

## Hard rules

1. **Never mutate first.** Read-only inspection only until the
   user replies to the unblock plan.
2. **Must check with the user** even if leftovers look obvious or
   the Jira says they block FT. No silent deletes/applies/restarts.
3. Present a concrete plan (objects + commands + risk), then
   **stop and wait** for feedback.
4. Act **only** as the user directs:
   - approve / yes / proceed → run the approved plan
   - modify → revise plan, show again, wait again
   - skip / defer / no → do not mutate; note decision and continue
5. Never delete/alter objects unrelated to the agreed leftovers.
6. Prefer the smallest cleanup (e.g. named stale CRs) over broad
   resets.
7. No tokens/customer data in Jira/learnings; redact under
   `~/agent-tmp/<ISSUE>/cluster/`.
8. Cleanup does **not** replace the code fix; it only restores a
   usable setup while the fix proceeds (or after no-code close).

## Steps

1. From RCA + prior cluster notes, list **candidate blockers**:
   names/kinds of stale objects, symptoms, who is blocked
   (FT / shared lab).
2. Re-check current state (**read-only** only): still present?
3. If nothing left: tell the user “no unblock needed” and continue
   to the next phase (no mutation).
4. If leftovers exist: **message the user** with this plan shape
   (required before any write):
   - What is still wrong (evidence, short)
   - Exact objects to change/delete
   - Exact commands (or equivalent MCP/API steps)
   - Risk / blast radius (traffic, shared tenants)
   - Why this helps (unblock FT / shared setup)
   - Ask explicitly: **approve / modify / skip?**
5. **Wait** for the user’s feedback. Do not proceed past this
   gate in the same turn without their reply.
6. On feedback:
   - **Approve:** run only the approved steps; re-verify leftovers
     are gone; save `~/agent-tmp/<ISSUE>/cluster/unblock.md`.
   - **Modify:** update the plan, show it again, wait again.
   - **Skip / defer:** record that; do not mutate.
7. Continue to `implement-ut.md` (code path) or finish no-code
   closeout.

## Examples (Flow CNI / CNS)

Plan to show the user first (do not run until they approve):

- Stale `ApplicationPolicy` / `IsolationPolicy` CRs after PC
  delete → `kubectl delete` those **named** CRs via bastion
  kubeconfig.
- Stale AddressGroup CRs → delete only orphaned AG CRs tied to
  the bug.

## Outputs

- Blockers found or “none”
- The plan that was shown to the user
- User decision: approved / modified / skipped
- Cleanup done only if approved; notes under agent-tmp
- Request **yes/proceed** to next phase (`implement-ut` or
  closeout completion)

## Done when

The user has been informed of leftovers (or lack thereof), has
given an unblock decision when cleanup was proposed, and any
approved cleanup has been verified.
