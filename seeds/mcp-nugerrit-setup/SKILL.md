---
name: mcp-nugerrit-setup
description: >-
  Set up the Gerrit MCP server in Cursor pointing at Nutanix's nugerrit
  (https://nugerrit.ntnxdpro.com) so the agent can query changes, get
  diffs and commit messages, post review comments, and run other Gerrit
  REST API operations. Use when the user asks to install, configure,
  set up, or troubleshoot the nugerrit MCP server, gerrit-mcp-server,
  ~/.cursor/mcp.json gerrit entry, nugerrit HTTP password / auth_token,
  or when the agent reports it cannot run Gerrit tools.
---

# nugerrit (Gerrit) MCP Server Setup

This skill installs the upstream Gerrit MCP server
(`https://gerrit.googlesource.com/gerrit-mcp-server`, mirrored at
`https://github.com/GerritCodeReview/gerrit-mcp-server`) and wires it
into Cursor pointing at Nutanix's Gerrit instance,
`https://nugerrit.ntnxdpro.com`.

Unlike `mcp-atlassian` (Docker) and `mcp-sourcegraph-setup` (remote
HTTP), this server runs **locally over stdio** from a Python virtual
environment. Cursor launches it on demand.

## Prerequisites

Verify before starting:

- Cursor IDE is installed and you can edit `~/.cursor/mcp.json`
- You can reach `https://nugerrit.ntnxdpro.com` from your machine
  (open it in a browser and sign in via SSO)
- `python3.11` or newer is on `PATH` (the upstream `pyproject.toml`
  declares `>=3.12` but the runtime works on `>=3.11` after a small
  source patch listed in Step 3)
- `git` and `curl` are installed

If any prerequisite is missing, stop and report it to the user instead
of improvising.

---

## Setup Workflow

Copy this checklist and track progress as you go:

```
Setup Progress:
- [ ] Step 1: Generate a nugerrit HTTP password
- [ ] Step 2: Clone gerrit-mcp-server into ~/.cursor/mcp-servers/
- [ ] Step 3: Build the venv and patch 3.12-only f-strings (if needed)
- [ ] Step 4: Write gerrit_config.json with nugerrit credentials
- [ ] Step 5: Add the gerrit entry to ~/.cursor/mcp.json
- [ ] Step 6: Verify auth with a direct REST API probe
- [ ] Step 7: Restart Cursor and verify the server in the MCP panel
- [ ] Step 8: Test a Gerrit tool call via the agent
```

### Step 1 — Generate a nugerrit HTTP password

1. Open `https://nugerrit.ntnxdpro.com` and sign in.
2. Click your avatar (top-right) → **Settings**.
3. In the left sidebar, open **HTTP Credentials**
   (URL: `https://nugerrit.ntnxdpro.com/settings/#HTTPCredentials`).
4. Click **Generate new password** and copy the value immediately.

Tokens are secrets. Treat them like passwords — never commit them to
git, paste them in chat threads, or share them with others.

Your nugerrit username is the same one in your existing git remote
URL, typically `<firstname>.<lastname>`.

### Step 2 — Clone gerrit-mcp-server

```bash
mkdir -p ~/.cursor/mcp-servers
git clone https://gerrit.googlesource.com/gerrit-mcp-server \
  ~/.cursor/mcp-servers/gerrit-mcp-server
```

If `gerrit.googlesource.com` is blocked from your network, the GitHub
mirror is equivalent:

```bash
git clone https://github.com/GerritCodeReview/gerrit-mcp-server \
  ~/.cursor/mcp-servers/gerrit-mcp-server
```

### Step 3 — Build the venv

The upstream `build-gerrit.sh` insists on Python 3.12 and the source
contains two Python 3.12-only f-string nestings. On a 3.11 host, do
this:

```bash
cd ~/.cursor/mcp-servers/gerrit-mcp-server

sed -i 's/requires-python = ">=3.12"/requires-python = ">=3.11"/' \
  pyproject.toml

python3.11 -m venv .venv
source .venv/bin/activate

pip install --quiet --index-url https://pypi.org/simple \
  -r uv-requirements.txt --require-hashes

uv pip compile pyproject.toml --generate-hashes \
  --output-file requirements.txt --extra dev \
  --extra-index-url https://pypi.org/simple
uv pip sync requirements.txt
uv build
WHEEL=$(ls dist/*.whl | head -n 1)
HASH=$(sha256sum "$WHEEL" | awk '{print $1}')
echo "$WHEEL --hash=sha256:$HASH" > local-requirements.txt
uv pip install -r local-requirements.txt --no-deps --require-hashes
rm local-requirements.txt
```

Then patch the two Python 3.12-only f-string lines so the server
imports on 3.11:

```bash
sed -i 's/{" "\.join(command)}/{'"'"' '"'"'.join(command)}/' \
  gerrit_mcp_server/main.py
sed -i 's/{change\["_number"\]}/{change['"'"'_number'"'"']}/g' \
  gerrit_mcp_server/main.py
sed -i 's/{change\["subject"\]}/{change['"'"'subject'"'"']}/g' \
  gerrit_mcp_server/main.py
```

Verify the module loads:

```bash
.venv/bin/python -c "import gerrit_mcp_server.main; print('OK')"
```

If Python 3.12 is available on the host, skip the `requires-python`
patch and the f-string sed commands — `python3.12 -m venv .venv`
followed by `./build-gerrit.sh` will work end-to-end.

### Step 4 — Write `gerrit_config.json`

Copy the template from this skill folder into the repo and edit it:

```bash
cp <skill-dir>/gerrit_config.json.template \
  ~/.cursor/mcp-servers/gerrit-mcp-server/gerrit_config.json
chmod 600 ~/.cursor/mcp-servers/gerrit-mcp-server/gerrit_config.json
$EDITOR ~/.cursor/mcp-servers/gerrit-mcp-server/gerrit_config.json
```

Replace these placeholders:

- `YOUR_NUGERRIT_USERNAME` — your firstname.lastname Gerrit username
- `PASTE_YOUR_NUGERRIT_HTTP_PASSWORD_HERE` — the value from Step 1

The file is JSON; validate it after editing:

```bash
python3 -m json.tool \
  ~/.cursor/mcp-servers/gerrit-mcp-server/gerrit_config.json > /dev/null \
  && echo OK
```

### Step 5 — Add the `gerrit` entry to `~/.cursor/mcp.json`

If `~/.cursor/mcp.json` already exists with other servers (for example
`mcp-atlassian` or `sourcegraph`), **merge** the `gerrit` entry into
the existing `mcpServers` object instead of overwriting the whole
file. Do not destroy the user's other servers.

The entry to add looks like this (also in `mcp.json.template`):

```json
"gerrit": {
  "command": "/home/YOUR_USERNAME/.cursor/mcp-servers/gerrit-mcp-server/.venv/bin/python",
  "args": [
    "/home/YOUR_USERNAME/.cursor/mcp-servers/gerrit-mcp-server/gerrit_mcp_server/main.py",
    "stdio"
  ],
  "env": {
    "PYTHONPATH": "/home/YOUR_USERNAME/.cursor/mcp-servers/gerrit-mcp-server/",
    "GERRIT_CONFIG_PATH": "/home/YOUR_USERNAME/.cursor/mcp-servers/gerrit-mcp-server/gerrit_config.json"
  }
}
```

Replace `YOUR_USERNAME` with your Linux/macOS username (`$USER`). Use
absolute paths — Cursor does not expand `~` in this file.

After saving, validate the JSON:

```bash
python3 -m json.tool ~/.cursor/mcp.json > /dev/null && echo OK
```

### Step 6 — Verify auth with a direct REST API probe

Before restarting Cursor, confirm the credentials work:

```bash
NUGERRIT_USER='your-username'
NUGERRIT_PW='your-http-password'
curl -sS -o /dev/null -w '%{http_code}\n' \
  -u "$NUGERRIT_USER:$NUGERRIT_PW" \
  https://nugerrit.ntnxdpro.com/a/accounts/self
```

- `200` → credentials work, you're ready.
- `401`/`403` → password is wrong or expired. Regenerate it in Step 1
  and update `gerrit_config.json`.

The `/a/` prefix is important — it's the authenticated REST endpoint.
Hitting `/accounts/self` (no `/a/`) returns `403` even with valid
credentials.

### Step 7 — Restart Cursor

MCP servers are loaded at Cursor startup. After editing `mcp.json`:

1. Quit Cursor completely (not just close the window).
2. Reopen Cursor.
3. Open any project — the agent now has the Gerrit tools available.

In Cursor → Settings → **Features** → **MCP Servers**, look for
`gerrit`. A green/connected indicator means the stdio server started.

### Step 8 — Test a Gerrit tool call

Ask the agent:

```
Using the gerrit MCP server, query the 10 most recent open changes
owned by me on nugerrit.ntnxdpro.com and list their change numbers
and subjects.
```

A successful response lists real change numbers and subjects from
nugerrit. A failure citing missing tools means MCP did not connect —
see [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

If both probes pass, MCP is fully installed. Mark all checklist items
complete.

---

## Sharing This Skill With Your Team (Git Workflow)

This skill folder is self-contained and safe to share — it contains
**no tokens or secrets**, only templates with placeholders.

### One-time: publish the skill

```bash
cd ~/.cursor/skills/mcp-nugerrit-setup
git init -b main
git add SKILL.md README.md TROUBLESHOOTING.md \
        mcp.json.template gerrit_config.json.template
git commit -m "Initial mcp-nugerrit-setup skill"
git remote add origin <your-team-git-url>
git push -u origin main
```

### Teammate install (one-time)

```bash
git clone <your-team-git-url> \
  ~/.cursor/skills/mcp-nugerrit-setup
```

Then they run this skill — the agent will walk them through Steps
1–8.

User-specific data (the password in `gerrit_config.json` and the
absolute paths in `~/.cursor/mcp.json`) lives **outside** the skill
folder, so `git pull` never overwrites their credentials.

---

## Security Notes

- `gerrit_config.json` contains a live HTTP password — `chmod 600` it
  and never commit it to any repo.
- Revoke the password immediately if it leaks
  (`https://nugerrit.ntnxdpro.com/settings/#HTTPCredentials` →
  Delete).
- This skill's templates ship with placeholder strings only; do not
  replace them with real values before pushing to git.

---

## Quick Reference

Let `<repo>` = `~/.cursor/mcp-servers/gerrit-mcp-server`.

| Action | Command / Location |
|--------|--------------------|
| Edit MCP config | `$EDITOR ~/.cursor/mcp.json` |
| Edit gerrit config | `$EDITOR <repo>/gerrit_config.json` |
| Validate JSON | `python3 -m json.tool <file> >/dev/null && echo OK` |
| Probe auth | `curl -u USER:PW <nugerrit>/a/accounts/self` |
| Generate password | nugerrit Settings → HTTP Credentials |
| MCP status | Cursor → Settings → Features → MCP Servers |
| Re-import test | `<repo>/.venv/bin/python -c 'import gerrit_mcp_server.main'` |

For errors not covered here, see
[TROUBLESHOOTING.md](TROUBLESHOOTING.md).
