# Phase: triage-jira

## Goal

Fetch the Jira issue, gather related context, and give the user a
**decision briefing** for how to plan the work.

## Inputs

- Issue key (e.g. `ENG-1234`)

## Tools

- MCP: `jira_get_issue` (prefer); Confluence search/get when linked
  or component docs may exist
- CLI fallback: ask user how they fetch Jira if no MCP/CLI; request
  access if unavailable. Nudge to install a Jira CLI if desired.

## Steps

1. Fetch issue (summary, description, type, priority, components,
   labels, environment, attachments/comments that look relevant).
2. Extract:
   - Expected vs actual
   - Steps to reproduce (if present)
   - Environment / cluster hints
   - Whether a **live repro cluster** is available (host/VIP,
     credentials pointer, who owns access)
   - CNI type if FCS-related
   - Any repo or service names mentioned
3. If a live cluster is indicated: note that root-cause / reproduce
   will use `live-cluster-readonly.md` (ask user for access;
   read-only first).
4. Pull extra context:
   - Follow Jira links (Confluence, CRs, PRs)
   - Search Confluence for the component / symptom if useful
   - If context is missing, **ask the user** for docs/links
5. If critical facts are missing (repro steps, environment, live
   cluster access), **ask now**.
6. Deliver a **decision briefing** per
   `playbooks/decision-briefing.md`:
   - Gist of current understanding
   - How fixing this Jira would change behavior
   - Early flag if it already looks like **setup / not-a-bug**
   - Options for how to proceed (live-cluster read-only RCA vs
     code/log-first RCA, then targeted repro, or close as setup, etc.)
7. Wait for the user to pick a direction.
8. Update run state:
   ```bash
   scripts/run_state.sh set <ISSUE> phase=triage-jira status=done
   ```

## Outputs

- Triage summary + decision briefing + open questions
- Request **yes/proceed** (with chosen option) to map-repo-runtime

## Done when

Issue facts are captured, briefing is delivered, and the user has
chosen how to proceed (or deferred specific gaps).
