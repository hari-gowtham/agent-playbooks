# mcp-nugerrit-setup

A Cursor Agent Skill that walks you through wiring the **Gerrit MCP
server** (`gerrit-mcp-server` from `gerrit.googlesource.com`) into
Cursor, pointing at Nutanix's Gerrit instance,
`https://nugerrit.ntnxdpro.com`.

This pairs naturally with `mcp-atlassian-setup` and
`mcp-sourcegraph-setup`:

- Atlassian gives the agent access to Jira/Confluence
- Sourcegraph gives the agent access to the code (read-only)
- nugerrit gives the agent access to **code reviews** — query changes,
  fetch diffs, post comments, publish reviews

## What you get after running this skill

- A configured `~/.cursor/mcp.json` with a `gerrit` server entry
- A local Python venv at
  `~/.cursor/mcp-servers/gerrit-mcp-server/.venv` running the upstream
  MCP server in stdio mode
- A `gerrit_config.json` (chmod 600) carrying your nugerrit HTTP
  credentials
- A Cursor agent that can call Gerrit query/diff/comment/publish tools
  via MCP, verified against `nugerrit.ntnxdpro.com`

## Install

Clone into your personal Cursor skills directory:

```bash
git clone <your-team-git-url> \
  ~/.cursor/skills/mcp-nugerrit-setup
```

Then in Cursor, ask the agent:

```
Set up the nugerrit MCP server for me.
```

The agent will discover this skill (via its description) and walk you
through Steps 1–8 in `SKILL.md`.

## Manual install (no agent)

If you'd rather do it yourself, follow `SKILL.md` directly. Summary:

1. Generate a nugerrit HTTP password at
   `https://nugerrit.ntnxdpro.com/settings/#HTTPCredentials`
2. `git clone https://gerrit.googlesource.com/gerrit-mcp-server
   ~/.cursor/mcp-servers/gerrit-mcp-server`
3. Build a Python 3.11+ venv (small upstream patches required on
   3.11; on 3.12+ the upstream `./build-gerrit.sh` works as-is)
4. Copy `gerrit_config.json.template` → repo root, fill in username
   and password, `chmod 600`
5. Merge the `gerrit` entry from `mcp.json.template` into
   `~/.cursor/mcp.json` (do not overwrite existing servers); replace
   `YOUR_USERNAME` with your Linux username
6. Verify with
   `curl -u USER:PW https://nugerrit.ntnxdpro.com/a/accounts/self`
   → expect `200`
7. Fully quit and reopen Cursor
8. Verify in Cursor → Settings → Features → MCP Servers

## Updates

```bash
cd ~/.cursor/skills/mcp-nugerrit-setup
git pull
```

Your password lives in
`~/.cursor/mcp-servers/gerrit-mcp-server/gerrit_config.json`, which is
**outside** this skill folder — `git pull` never touches it. Same for
the absolute paths in `~/.cursor/mcp.json`.

## Files in this repo

| File | Purpose |
|------|---------|
| `SKILL.md` | Main instructions the agent follows |
| `mcp.json.template` | Drop-in `gerrit` entry for `~/.cursor/mcp.json` |
| `gerrit_config.json.template` | Drop-in nugerrit auth config for the server |
| `TROUBLESHOOTING.md` | Common errors and how to fix them |
| `README.md` | This file |

## Security

- Templates contain **placeholder values only**. Never replace the
  placeholders and commit the result.
- Your real `gerrit_config.json` is per-user, `chmod 600`, and must
  not be shared.
- If a password leaks, revoke it at
  `https://nugerrit.ntnxdpro.com/settings/#HTTPCredentials`.

## Requirements

- Cursor IDE
- Network access from your machine to
  `https://nugerrit.ntnxdpro.com` and `https://gerrit.googlesource.com`
  (or the GitHub mirror)
- A nugerrit account with HTTP credentials
- Python 3.11+ and `git`, `curl` on `PATH`

## Default URL

This skill ships with the Nutanix Gerrit instance:

- nugerrit: `https://nugerrit.ntnxdpro.com`

Edit it in `gerrit_config.json` (and the `default_gerrit_base_url`
key) if your organization uses a different Gerrit host.

## Questions

If something doesn't work, check `TROUBLESHOOTING.md` first, then
ping the person who shared this repo with you.
