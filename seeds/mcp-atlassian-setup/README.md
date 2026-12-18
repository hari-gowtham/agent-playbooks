# mcp-atlassian-setup

A Cursor Agent Skill that walks you through installing the Atlassian
MCP server so the Cursor agent can read and update **Jira** and search
**Confluence** on your behalf.

This is the foundation for any agent workflow that touches Atlassian —
for example, the bug playbooks cannot run without it.

## What you get after running this skill

- A configured `~/.cursor/mcp.json` with the `mcp-atlassian` server
- A running `mcp-atlassian` Docker container
- Verified Jira issue access from the Cursor agent
- Verified Confluence search from the Cursor agent

## Install

Clone into your personal Cursor skills directory:

```bash
git clone <your-team-git-url> \
  ~/.cursor/skills/mcp-atlassian-setup
```

Then in Cursor, ask the agent:

```
Set up the Atlassian MCP server for me.
```

The agent will discover this skill (via its description) and walk you
through Steps 1–7 in `SKILL.md`.

## Manual install (no agent)

If you'd rather do it yourself, follow `SKILL.md` directly. Summary:

1. Generate a Jira PAT at `https://jira.nutanix.com`
2. Generate a Confluence PAT at `https://confluence.eng.nutanix.com:8443/`
3. Copy `mcp.json.template` to `~/.cursor/mcp.json` and paste your tokens
4. `chmod 600 ~/.cursor/mcp.json`
5. Fully quit and reopen Cursor
6. Verify: `docker ps --filter name=mcp-atlassian`

## Updates

```bash
cd ~/.cursor/skills/mcp-atlassian-setup
git pull
```

Your tokens live in `~/.cursor/mcp.json`, which is **outside** this
skill folder — `git pull` never touches them.

## Files in this repo

| File | Purpose |
|------|---------|
| `SKILL.md` | Main instructions the agent follows |
| `mcp.json.template` | Drop-in template for `~/.cursor/mcp.json` |
| `TROUBLESHOOTING.md` | Common errors and how to fix them |
| `README.md` | This file |

## Security

- `mcp.json.template` contains **placeholder tokens only**. Never
  replace the placeholders and commit the result.
- Your real `~/.cursor/mcp.json` is per-user and must not be shared.
- If a token leaks, revoke it from Jira/Confluence → Profile →
  Personal Access Tokens.

## Requirements

- Cursor IDE
- Docker (rootless or with non-sudo `docker` group access)
- Jira and Confluence accounts on the configured URLs
- Network access from your machine to those URLs

## Default URLs

This skill ships with Nutanix URLs:

- Jira: `https://jira.nutanix.com`
- Confluence: `https://confluence.eng.nutanix.com:8443/`

Edit them in `~/.cursor/mcp.json` if your organization uses different
hosts.

## Questions

If something doesn't work, check `TROUBLESHOOTING.md` first, then ping
the person who shared this repo with you.
