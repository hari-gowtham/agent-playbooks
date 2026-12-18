---
name: mcp-sourcegraph-setup
description: >-
  Set up the Sourcegraph MCP server in Cursor so the agent can run
  keyword and semantic code search, fetch files and repository content,
  and use Sourcegraph Deep Search across the Nutanix codebase. Use when
  the user asks to install, configure, set up, or troubleshoot the
  Sourcegraph MCP server, sourcegraph.ntnxdpro.com, ~/.cursor/mcp.json
  sourcegraph entry, Sourcegraph access tokens, or when the agent
  reports it cannot run Sourcegraph search tools.
---

# Sourcegraph MCP Server Setup

This skill installs and verifies the Sourcegraph MCP server so Cursor's
agent can run code search, read files, and run Deep Search against the
Nutanix Sourcegraph instance via the Model Context Protocol.

Unlike `mcp-atlassian`, Sourcegraph's MCP server is **hosted by the
Sourcegraph instance itself** at `/.api/mcp` — there is no Docker
container to run locally. Cursor connects to it over HTTP with your
personal access token.

## Prerequisites

Verify before starting:

- Cursor IDE is installed and you can edit `~/.cursor/mcp.json`
- You can reach `https://sourcegraph.ntnxdpro.com` from your machine
  (open it in a browser and sign in)
- Your Sourcegraph account has access to the repositories you want the
  agent to search

If any prerequisite is missing, stop and report it to the user instead
of improvising.

---

## Setup Workflow

Copy this checklist and track progress as you go:

```
Setup Progress:
- [ ] Step 1: Generate a Sourcegraph access token
- [ ] Step 2: Add the sourcegraph entry to ~/.cursor/mcp.json
- [ ] Step 3: Restart Cursor (fully quit, reopen)
- [ ] Step 4: Verify the server shows up in Cursor's MCP panel
- [ ] Step 5: Test code search via the agent
- [ ] Step 6: Test file fetch / Deep Search via the agent
```

### Step 1 — Generate a Sourcegraph access token

1. Open Sourcegraph: `https://sourcegraph.ntnxdpro.com`
2. Sign in with your usual SSO / account
3. Click your avatar (top-right) → **Settings**
4. In the left sidebar, open **Access tokens**
5. Click **Generate new token**:
   - Note: `Cursor MCP`
   - Scope: leave the default (`user:all`) unless your admin says
     otherwise
6. Copy the token value immediately — it is shown only once.

Tokens are secrets. Treat them like passwords — never commit them to
git, paste them in chat threads, or share them with others.

### Step 2 — Add the sourcegraph entry to `~/.cursor/mcp.json`

If `~/.cursor/mcp.json` does not exist, create it from the template in
this skill:

```bash
mkdir -p ~/.cursor
cp <skill-dir>/mcp.json.template ~/.cursor/mcp.json
chmod 600 ~/.cursor/mcp.json
```

If `~/.cursor/mcp.json` already exists with other servers (for example
`mcp-atlassian`), **merge** the `sourcegraph` entry into the existing
`mcpServers` object instead of overwriting the whole file. Do not
destroy the user's other servers.

The entry to add looks like this:

```json
"sourcegraph": {
  "url": "https://sourcegraph.ntnxdpro.com/.api/mcp",
  "type": "http",
  "headers": {
    "Authorization": "token REPLACE_WITH_YOUR_SOURCEGRAPH_TOKEN"
  }
}
```

Then edit `~/.cursor/mcp.json` and replace the placeholder:

- `REPLACE_WITH_YOUR_SOURCEGRAPH_TOKEN`

Keep the literal word `token ` (with a trailing space) before the token
value — Sourcegraph expects the header format
`Authorization: token <value>`, not `Bearer <value>`.

After saving, validate the JSON:

```bash
python3 -m json.tool ~/.cursor/mcp.json > /dev/null && echo OK
```

### Step 3 — Restart Cursor

MCP servers are loaded at Cursor startup. After editing `mcp.json`:

1. Quit Cursor completely (not just close the window)
2. Reopen Cursor
3. Open any project — the agent now has the Sourcegraph tools available

### Step 4 — Verify the server in Cursor

1. Open Cursor settings → **Features** → **MCP Servers**
2. Look for `sourcegraph` in the list
3. It should show a green / connected indicator
4. If it's listed but greyed out, click it and read the error message —
   then jump to [TROUBLESHOOTING.md](TROUBLESHOOTING.md)

You can also probe the endpoint directly:

```bash
SG_TOKEN='paste-your-token'
curl -sS -o /dev/null -w '%{http_code}\n' \
  -H "Authorization: token $SG_TOKEN" \
  https://sourcegraph.ntnxdpro.com/.api/mcp
```

A `200`, `204`, or `405` response means the endpoint is reachable and
your token is accepted. `401`/`403` means the token is wrong.

### Step 5 — Test code search via the agent

Ask the agent in Cursor:

```
Using Sourcegraph, search for "func NewClient" in the util-master
repo and show me the top 3 results.
```

A successful response shows file paths, line numbers, and a few lines
of context. A failure citing missing tools means MCP did not connect —
see TROUBLESHOOTING.

### Step 6 — Test file fetch / Deep Search

Ask the agent:

```
Using Sourcegraph, read the README.md of the util-master repository
and summarize what it does.
```

Or for a harder probe:

```
Use Sourcegraph Deep Search to find where gRPC connection pooling is
implemented across our repos.
```

A successful response references real files in `sourcegraph.ntnxdpro.com`.

If both tests pass, MCP is fully installed. Mark all checklist items
complete.

---

## Sharing This Skill With Your Team (Git Workflow)

This skill folder is self-contained and safe to share — it contains
**no tokens or secrets**, only a template with placeholders.

### One-time: publish the skill

```bash
cd ~/.cursor/skills/mcp-sourcegraph-setup
git init -b main
git add SKILL.md mcp.json.template README.md TROUBLESHOOTING.md
git commit -m "Initial mcp-sourcegraph-setup skill"
git remote add origin <your-team-git-url>
git push -u origin main
```

### Teammate install (one-time)

```bash
git clone <your-team-git-url> \
  ~/.cursor/skills/mcp-sourcegraph-setup
```

Then they run this skill — the agent will walk them through Steps 1–6.

### Updates

```bash
cd ~/.cursor/skills/mcp-sourcegraph-setup
git pull
```

User-specific data (the token in `~/.cursor/mcp.json`) is **outside**
the skill folder, so `git pull` never overwrites their credentials.

---

## Security Notes

- `~/.cursor/mcp.json` contains a live token — `chmod 600` it and never
  commit it to any repo.
- Revoke the token immediately if it leaks (Sourcegraph → Settings →
  Access tokens → Delete).
- This skill's `mcp.json.template` ships with a placeholder string
  only; do not replace it with a real token before pushing to git.

---

## Quick Reference

| Action | Command / Location |
|--------|--------------------|
| Edit config | `$EDITOR ~/.cursor/mcp.json` |
| Validate JSON | `python3 -m json.tool ~/.cursor/mcp.json` |
| Probe endpoint | `curl -H "Authorization: token $SG_TOKEN" https://sourcegraph.ntnxdpro.com/.api/mcp` |
| Generate token | `https://sourcegraph.ntnxdpro.com/users/<you>/settings/tokens` |
| MCP status in Cursor | Settings → Features → MCP Servers |

For errors not covered here, see
[TROUBLESHOOTING.md](TROUBLESHOOTING.md).
