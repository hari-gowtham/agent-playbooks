# Fix iteration loops (UT + cluster)

## Unit test loop (`implement-ut`)

1. Run the relevant UTs.
2. If they **fail**: diagnose, fix code, re-run the same UTs.
3. **Repeat until they succeed.**
4. Do not advance while red unless the user explicitly overrides
   after seeing the failure.

### Stuck on the same UT failure

If the **same** failure repeats across attempts (same assertion /
error with no meaningful progress): **stop and tell the user** —
include failure signature, what was tried, and ask how to proceed.

### New failure after fixing the previous

If one failure is fixed and a **different** failure appears: **tell
the user**, then **continue** fixing the new one (same loop).

## Cluster apply + verify loop (`patch-deploy` + `verify-fix`)

1. Apply the fix on the cluster (after user ack for mutations).
2. Verify (repro path / checks).
3. If it **does not work**: investigate why (logs/status,
   `live-cluster-readonly` style reads), fix again, re-apply,
   verify again.
4. **Repeat until it works.**

### Stuck on the same cluster symptom

If the **same** post-fix symptom keeps recurring with no progress:
**stop and tell the user** so they can decide (rollback, different
approach, more access, etc.).

### New symptom after fixing the previous

If the original symptom is fixed but a **new** issue appears: **tell
the user**, then **continue** investigating/fixing the new one
unless they say stop.

## Evidence

Keep short attempt notes under `~/agent-tmp/<ISSUE>/iterate/`
(commands, failure signature, what changed). Redact secrets.
