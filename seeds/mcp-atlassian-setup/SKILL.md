---
name: mcp-atlassian-setup
description: >-
  Set up the Atlassian MCP server in Cursor to give the agent access to
  Jira and Confluence (read issues, post comments, transition status,
  search Confluence). Use when the user asks to install, configure, set
  up, or troubleshoot the Jira MCP server, Confluence MCP server,
  mcp-atlassian, ~/.cursor/mcp.json, Atlassian tokens, or when the agent
  reports it cannot fetch Jira issues.
---

# Atlassian MCP Server Setup (Jira + Confluence)

This skill installs and verifies the `mcp-atlassian` server so Cursor's
agent can talk to Jira and Confluence via the Model Context Protocol.

A single MCP server (`ghcr.io/sooperset/mcp-atlassian`) covers both Jira
and Confluence. Setup is ~10 minutes and is a one-time prerequisite for
any workflow that touches Atlassian (e.g. the bug playbooks).

## Prerequisites

Verify before starting:

- Docker is installed and the user can run containers without `sudo`
  (`docker --version`)
- Network access to the Atlassian hosts (default Nutanix URLs below)
- A Jira account (to generate a Personal Access Token)
- A Confluence account (to generate a Personal Access Token)

If any prerequisite is missing, stop and report it to the user instead
of improvising.

---

## Setup Workflow

Copy this checklist and track progress as you go:

```
Setup Progress:
- [ ] Step 1: Generate Jira Personal Access Token
- [ ] Step 2: Generate Confluence Personal Access Token
- [ ] Step 3: Create ~/.cursor/mcp.json from template
- [ ] Step 4: Restart Cursor (fully quit, reopen)
- [ ] Step 5: Verify container is running
- [ ] Step 6: Test Jira access via the agent
- [ ] Step 7: Test Confluence access via the agent
```

### Step 1 — Generate a Jira Personal Access Token

1. Open Jira: `https://jira.nutanix.com`
2. Click your avatar (top-right) → **Profile**
3. Open **Personal Access Tokens** in the left sidebar
4. Click **Create token**:
   - Name: `Cursor MCP`
   - Expiry: leave default (or per your org's policy)
5. Copy the token value immediately — it is shown only once.

### Step 2 — Generate a Confluence Personal Access Token

1. Open Confluence: `https://confluence.eng.nutanix.com:8443/`
2. Click your avatar (top-right) → **Settings**
3. Open **Personal Access Tokens**
4. Click **Create token**:
   - Name: `Cursor MCP`
5. Copy the token value.

Tokens are secrets. Treat them like passwords — never commit them to
git, paste them in chat threads, or share them with others.

### Step 3 — Create `~/.cursor/mcp.json`

Use the template in this skill as the base:

```bash
mkdir -p ~/.cursor
cp <skill-dir>/mcp.json.template ~/.cursor/mcp.json
chmod 600 ~/.cursor/mcp.json
```

Then edit `~/.cursor/mcp.json` and replace the two placeholders:

- `REPLACE_WITH_YOUR_JIRA_TOKEN`
- `REPLACE_WITH_YOUR_CONFLUENCE_TOKEN`

If `~/.cursor/mcp.json` already exists with other servers, **merge** the
`mcp-atlassian` entry into the existing `mcpServers` object instead of
overwriting the whole file. Do not destroy the user's other servers.

The full template content is also embedded below for reference:

```json
{
  "mcpServers": {
    "mcp-atlassian": {
      "command": "docker",
      "args": [
        "run", "-i", "--rm",
        "--stop-timeout", "5",
        "--init",
        "--name", "mcp-atlassian",
        "-e", "CONFLUENCE_URL",
        "-e", "CONFLUENCE_PERSONAL_TOKEN",
        "-e", "JIRA_URL",
        "-e", "JIRA_PERSONAL_TOKEN",
        "ghcr.io/sooperset/mcp-atlassian:latest"
      ],
      "env": {
        "CONFLUENCE_URL":
          "https://confluence.eng.nutanix.com:8443/",
        "CONFLUENCE_PERSONAL_TOKEN":
          "REPLACE_WITH_YOUR_CONFLUENCE_TOKEN",
        "JIRA_URL": "https://jira.nutanix.com",
        "JIRA_PERSONAL_TOKEN":
          "REPLACE_WITH_YOUR_JIRA_TOKEN"
      }
    }
  }
}
```

### Step 4 — Restart Cursor

MCP servers are loaded at Cursor startup. After editing `mcp.json`:

1. Quit Cursor completely (not just close the window)
2. Reopen Cursor
3. Open any project — the agent now has the Atlassian tools available

### Step 5 — Verify the Container is Running

```bash
docker ps --filter name=mcp-atlassian \
  --format 'table {{.Names}}\t{{.Status}}\t{{.Image}}'
```

Expected output: one row showing `mcp-atlassian` with status `Up …` and
image `ghcr.io/sooperset/mcp-atlassian:latest`.

If no row appears, see [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

### Step 6 — Test Jira Access

Ask the agent in Cursor:

```
Fetch Jira issue <YOUR-PROJECT>-1 and summarize it.
```

A successful response shows the summary, status, assignee and a few
recent comments. A 401/403 means the token is wrong — regenerate it.

### Step 7 — Test Confluence Access

Ask the agent:

```
Search Confluence for "<a short query you know matches>" and show me
the top 3 results.
```

A successful response lists page titles with URLs.

If both tests pass, MCP is fully installed. Mark all checklist items
complete and proceed to use the bug playbooks.

---

## Sharing This Skill With Your Team (Git Workflow)

This skill folder is self-contained and safe to share — it contains
**no tokens or secrets**, only a template with placeholders.

### One-time: publish the skill

```bash
cd ~/.cursor/skills/mcp-atlassian-setup
git init -b main
git add SKILL.md mcp.json.template README.md TROUBLESHOOTING.md
git commit -m "Initial mcp-atlassian-setup skill"
git remote add origin <your-team-git-url>
git push -u origin main
```

### Teammate install (one-time)

```bash
git clone <your-team-git-url> \
  ~/.cursor/skills/mcp-atlassian-setup
```

Then they run this skill — the agent will walk them through Steps 1–7.

### Updates

```bash
cd ~/.cursor/skills/mcp-atlassian-setup
git pull
```

User-specific data (tokens in `~/.cursor/mcp.json`) is **outside** the
skill folder, so `git pull` never overwrites their credentials.

---

## Security Notes

- `~/.cursor/mcp.json` contains live tokens — `chmod 600` it and never
  commit it to any repo.
- Regenerate the token immediately if it leaks (Jira/Confluence →
  Profile → Personal Access Tokens → Revoke).
- This skill's `mcp.json.template` ships with placeholder strings only;
  do not replace them with real tokens before pushing to git.

---

## Quick Reference

| Action | Command |
|--------|---------|
| Check container | `docker ps --filter name=mcp-atlassian` |
| View logs | `docker logs mcp-atlassian` |
| Restart container | `docker restart mcp-atlassian` |
| Pull latest image | `docker pull ghcr.io/sooperset/mcp-atlassian:latest` |
| Edit config | `$EDITOR ~/.cursor/mcp.json` |

For errors not covered here, see
[TROUBLESHOOTING.md](TROUBLESHOOTING.md).
