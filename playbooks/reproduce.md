# Phase: reproduce

## Goal

Use the RCA from `root-cause.md` to reproduce the bug **end-to-end**
on the mapped runtime/PC — **after** agreeing a repro plan with the
user. The repro must test the RCA's predicted trigger → code path →
symptom, not just collect logs. Live-cluster read-only inspection is
preferred when a live repro cluster is available. For race/timing bugs
where a clean trigger is impractical, **instrument the code**
(temporary logging, synthetic timing, test harness) to make the race
reproducible — record what was added and why. If the repro contradicts
the RCA, return to `root-cause.md` and revise it.

## Inputs

- RCA + mapping from prior phases
- SSH / cluster access (ask user; secrets only after confirm)
- `playbooks/live-cluster-readonly.md` when live cluster exists
- `learnings/misc/entity-apis.*` for entity creation
- `seeds/uranus-api-files/` for OpenAPI-driven calls
- `playbooks/decision-briefing.md`

## Tools

- SSH to PC/cluster (read-only first)
- Internal API reference (microseg v4.4) — understand APIs first
- Uranus/OpenAPI specs + curl (see seed)
- MCP `nutanix-v4-mcp` / `flow` when available
- Confluence for repro/runbook context when relevant

## Steps

1. Start from `root-cause.md`: note the user-selected hypothesis (when
   multiple were plausible), its predicted trigger, code path, symptom,
   and evidence / instrumentation. If the RCA has no testable prediction,
   return to root-cause before continuing.
2. Detect whether Jira/user mentions a **live repro cluster**.
   If yes: follow `live-cluster-readonly.md` — ask for access,
   enter read-only, collect logs/status before mutating.
3. Confirm SSH/cluster target with user (or from
   `learnings/runtime/secrets.local.yaml` after confirming which
   entry). Do not assume lab PC equals the live cluster.
4. Gather repro context (Jira steps, RCA, Confluence runbooks, API
   docs). Ask the user if steps or env details are missing.
5. **Decision briefing before executing repro**
   (`decision-briefing.md`):
   - Gist: what exists (topology, entities, live status/logs) and the
     RCA hypothesis
   - How we will trigger or observe the predicted causal chain
   - Options: live read-only only vs recreate entities vs alternate
     runtime/PC, API vs UI, etc.
   - Wait for the user to choose
6. If the chosen plan needs **new** entities (and user allowed
   mutations):
   - Read
     https://developers.internal.nutanix.com/api-reference?namespace=microseg&version=v4.4
   - Also use `seeds/uranus-api-files/SKILL.md`
   - Prefer MCP v4/flow tools when available; else curl
   - Confirm before mutating API calls
   - Do not commit or paste passwords / customer data
7. Execute the **chosen** repro plan end-to-end (trigger → observable symptom → evidence). For race/timing: apply minimal instrumentation first, then trigger.
8. Capture evidence in `<scratch_dir>/repro/` and
   `<scratch_dir>/cluster/` as applicable. Redact secrets/customer
   data. Evidence must be sufficient to confirm or refute the RCA's
   predicted code path → symptom.
9. Compare the result with the RCA:
   - **Matches:** record that the RCA is repro-confirmed.
   - **Contradicts:** record the mismatch and return to `root-cause.md`
     to revise it; do not implement the old RCA.
   - **Inconclusive / cannot reproduce:** record attempts and the gap;
     ask whether to iterate RCA/repro or accept the gap.

## Outputs

- Repro plan briefing (pre-ack) then result + evidence paths
- RCA status: confirmed / refuted / inconclusive
- Open questions if blocked
- Request **yes/proceed** to unblock-cluster / implement-ut, or back to
  root-cause if the RCA needs revision

## Done when

Bug is reproduced **end-to-end** (or via agreed instrumentation for race/timing) and evidence confirms the RCA, or user explicitly accepts a logs-only/no-repro path with noted gap. A contradicting result loops back to root-cause. Request **yes/proceed** (harness question tool or chat wait) to unblock-cluster / implement-ut, or root-cause when the RCA needs revision.
