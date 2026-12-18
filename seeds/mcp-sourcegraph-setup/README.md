# mcp-sourcegraph-setup

A Cursor Agent Skill that walks you through wiring the **Sourcegraph
MCP server** into Cursor so the agent can run keyword and semantic code
search, read files and repositories, and run Deep Search against the
Nutanix Sourcegraph instance.

This pairs naturally with `mcp-atlassian-setup`: Atlassian gives the
agent access to Jira/Confluence, Sourcegraph gives it access to the
code.

## What you get after running this skill

- A configured `~/.cursor/mcp.json` with a `sourcegraph` server entry
- A Cursor agent that can call Sourcegraph search, file read, and Deep
  Search tools via MCP
- Verified code search against `sourcegraph.ntnxdpro.com`

## Install

Clone into your personal Cursor skills directory:

```bash
git clone <your-team-git-url> \
  ~/.cursor/skills/mcp-sourcegraph-setup
```

Then in Cursor, ask the agent:

```
Set up the Sourcegraph MCP server for me.
```

The agent will discover this skill (via its description) and walk you
through Steps 1–6 in `SKILL.md`.

## Manual install (no agent)

If you'd rather do it yourself, follow `SKILL.md` directly. Summary:

1. Generate a Sourcegraph access token at
   `https://sourcegraph.ntnxdpro.com` → Settings → Access tokens
2. Merge the `sourcegraph` entry from `mcp.json.template` into
   `~/.cursor/mcp.json` (do not overwrite existing servers)
3. Replace `REPLACE_WITH_YOUR_SOURCEGRAPH_TOKEN` with your token
4. `chmod 600 ~/.cursor/mcp.json`
5. Fully quit and reopen Cursor
6. Verify in Cursor → Settings → Features → MCP Servers

## Updates

```bash
cd ~/.cursor/skills/mcp-sourcegraph-setup
git pull
```

Your token lives in `~/.cursor/mcp.json`, which is **outside** this
skill folder — `git pull` never touches it.

## Files in this repo

| File | Purpose |
|------|---------|
| `SKILL.md` | Main instructions the agent follows |
| `mcp.json.template` | Drop-in template for `~/.cursor/mcp.json` |
| `TROUBLESHOOTING.md` | Common errors and how to fix them |
| `README.md` | This file |

## Security

- `mcp.json.template` contains a **placeholder token only**. Never
  replace the placeholder and commit the result.
- Your real `~/.cursor/mcp.json` is per-user and must not be shared.
- If a token leaks, revoke it from Sourcegraph → Settings → Access
  tokens.

## Requirements

- Cursor IDE
- Network access from your machine to `https://sourcegraph.ntnxdpro.com`
- A Sourcegraph account with access to the repos you want to search

## Default URL

This skill ships with the Nutanix Sourcegraph instance:

- Sourcegraph: `https://sourcegraph.ntnxdpro.com`

Edit it in `~/.cursor/mcp.json` if your organization uses a different
host. The MCP endpoint is always `<instance>/.api/mcp`.

## Questions

If something doesn't work, check `TROUBLESHOOTING.md` first, then ping
the person who shared this repo with you.
