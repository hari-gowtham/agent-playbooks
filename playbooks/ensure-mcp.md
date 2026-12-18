# Ensure MCP availability

## Goal

Prefer MCP for Jira, Gerrit, and related tools. Sourcegraph is also
MCP, but it is the **fallback** for code search after local search
(`playbooks/code-search.md`). If a needed server is missing, nudge the
user and help install it using the setup seeds. Credentials live only
in the non-transferable secrets file (never commit, never paste into
learnings/chat).

## Non-transferable secrets

Path (gitignored):

`~/agent-playbooks/learnings/runtime/mcp.secrets.local.yaml`

Also: `learnings/runtime/secrets.local.yaml` for PC SSH.

Tracked templates (no secrets):

- `~/agent-playbooks/config/mcp.json.template`
- `~/agent-playbooks/config/mcp.secrets.example.yaml`

## When to run

At the start of `orchestrate-bug` / `orchestrate-review` / standalone
`address-comments`, and whenever a phase needs a tool that is unavailable.

## Detection

| Need | MCP signals (examples) | If missing |
|------|------------------------|------------|
| Jira | `jira_get_issue`, atlassian server | Install via seed |
| Sourcegraph | `keyword_search`, `nls_search` | Install via seed |
| Gerrit | `query_changes`, `get_file_diff` | Install via seed |
| Flow/v4 APIs | flow / nutanix-v4 tools | Install or use Uranus curl |

Also run: `scripts/check_mcp.sh`

## If missing — nudge and install

1. Tell the user which MCP is missing and why it is needed.
2. Point to the matching setup playbook/seed:
   - Atlassian: `seeds/mcp-atlassian-setup/SKILL.md`
   - nugerrit: `seeds/mcp-nugerrit-setup/SKILL.md`
   - Sourcegraph: `seeds/mcp-sourcegraph-setup/SKILL.md`
3. Offer to run the setup skill steps **now** (with user yes/proceed).
4. Write/update secrets only in `mcp.secrets.local.yaml` (gitignored).
5. For Cursor: merge into `~/.cursor/mcp.json` from template + secrets
   (chmod 600). Restart Cursor when required.
6. For OpenCode/`nutanix-harness`: merge into the harness MCP override
   (`~/.config/nutanix-harness/mcp.json` or managed path) using the
   same secrets file — never commit that override if it contains
   tokens.
7. Re-check tools; if still missing, fall back to CLI and keep
   nudging.

## Hard rules

- Never commit tokens/passwords.
- Never print full tokens in chat.
- Prefer MCP when present; CLI fallback only after nudge.
