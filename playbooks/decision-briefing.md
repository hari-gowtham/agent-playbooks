# Decision briefing (required at key planning points)

## Goal

Before the user commits to a path, present enough context to choose.
Do **not** silently pick one approach when meaningful alternatives
exist.

## When required

Use this briefing format at least for:

1. After Jira triage / work planning (before RCA, heavy repro, or coding)
2. When RCA evidence leaves multiple plausible hypotheses (user selects
   which one to pursue)
3. Before executing an RCA-guided reproduce plan
4. Before implementing a fix (after RCA + repro)
5. Before **unblocking** the live/setup cluster after RCA / repro
   (leftover CRs/state) — show the plan, wait for feedback;
   see `unblock-cluster.md`
6. Before addressing review comments (plan → ack)

Also use it whenever a phase surfaces a non-trivial fork.

## Context gathering (do this first)

1. Jira issue + comments/links
2. Code / call graph (local first per `playbooks/code-search.md`;
   Sourcegraph fallback)
3. **Confluence** (MCP `confluence_search` / `confluence_get_page`
   when available) for design/runbooks related to the component
4. Prior CRs/commits for the same symptom
5. Learnings under `learnings/`

If needed context is missing (no Confluence hit, unclear design,
missing env docs): **ask the user** for the doc link or explanation.
Do not invent product behavior.

## Required briefing shape

Present to the user (keep concise, structured):

### 1. Gist — what exists today
- Current behavior / code path / entities involved
- Relevant docs found (Jira, Confluence titles/URLs, code refs)
- Gaps still unknown

### 2. How a fix would change it
- Intended end state for this Jira
- What code/config/runtime behavior changes

### 3. Options (always ≥1; prefer ≥2 when real alternatives exist)
For each option:
- Approach (1–3 lines)
- Pros / cons / risk
- Scope (repos/files rough)
- Test / repro implications

### 4. Recommendation (optional)
One preferred option + why — still wait for the user to choose.

### 5. Ask
Explicit: which option to proceed with (or what info is still needed).

## Hard rules

- Wait for the user's choice / **yes/proceed** before executing the
  chosen path — ask explicitly and block until user answers. Use your harness's question tool when available (OpenCode: `question`, Claude: `AskQuestion`, Cursor: chat ask) — otherwise wait for free-text `yes`/`proceed` in chat. Never invent a tool name. No silent auto-continue.
- No tokens or customer data in the briefing.
- Prefer Confluence + code evidence over guesswork; ask immediately (same harness question/chat mechanism) when absent.
