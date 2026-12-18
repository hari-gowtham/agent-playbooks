# Claude CLI entry

Load and follow the portable playbooks in `~/agent-playbooks`.

1. Start with `AGENTS.md`.
2. For a Jira bug: `playbooks/orchestrate-bug.md`.
3. For reviewing others: `playbooks/orchestrate-review.md`.
4. Use MCP tools if this environment exposes them; otherwise use
   the CLI fallbacks in each playbook.
5. Phase gates, learnings, run state, and secret rules in
   `AGENTS.md` and `learnings/README.md` are mandatory.
6. Local UTs must pass before leaving implement-ut.
7. MCP: prefer tools; if missing follow `playbooks/ensure-mcp.md`
   and `seeds/mcp-*-setup/`. Secrets only in
   `learnings/runtime/mcp.secrets.local.yaml` (gitignored).
