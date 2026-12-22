# Phase: verify-fix

## Goal

Confirm the deployed fix on the target. End-to-end verification is
preferred; when that is impractical (live unavailable, cost), a
**RCA-based verification** is acceptable if RCA + repro were solid (or
the repro gap was explicitly accepted) — but note the gap.

## Inputs

- Confirmed RCA + repro evidence (or documented repro gap), deployed
  build, `fix-iterate.md`

## Steps

1. Prefer **end-to-end** repeat of the `reproduce.md` path when one exists (same trigger → symptom check). If end-to-end on the live target is unavailable and the RCA was already repro-confirmed (or the repro gap was explicitly accepted), **RCA-based verification** is allowed: verify that the fix addresses the traced code path / log-derived causal chain and that the repro predictor now predicts “fixed.”
2. Compare before/after behavior.
3. Collect short verification notes under `<scratch_dir>/verify/`
   (redact secrets). Note whether verification was end-to-end or
   RCA-based and why.
4. If **failed**:
   - Investigate why (logs/status; read-only first)
   - Inform the user of the failure signature
   - Fix → re-apply (`patch-deploy`) → verify again
   - **Repeat until it works** (`fix-iterate.md`)
   - Same symptom stuck across attempts → **stop and ask user**
   - Original fixed but **new** issue appears → **inform user**,
     continue fixing unless they stop you
5. Do not forge-submit while verification is still red (unless user
   overrides).

## Outputs

- Pass/fail + evidence; iteration notes if any
- Request **yes/proceed** to forge-submit (only if pass or user
  overrides)

## Done when

User accepts verification outcome (preferably green end-to-end; RCA-based green is acceptable when end-to-end is impractical and the RCA + repro evidence or accepted gap is documented). Request **yes/proceed** (harness question tool or chat wait) to forge-submit.
