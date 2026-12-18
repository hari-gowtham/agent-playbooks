# Troubleshooting `mcp-atlassian`

Read this when the main workflow in `SKILL.md` reports a failure.
Diagnose by reading evidence first (container status, logs, HTTP
probes) before changing anything.

## 1. Container is not running

Symptom: `docker ps --filter name=mcp-atlassian` returns no rows.

Diagnose:

```bash
docker ps -a --filter name=mcp-atlassian \
  --format 'table {{.Names}}\t{{.Status}}\t{{.Image}}'
docker logs mcp-atlassian 2>&1 | tail -50
```

Common causes:

- **Cursor not restarted after editing `mcp.json`** — quit Cursor
  completely and reopen.
- **JSON is invalid** — validate:
  ```bash
  python3 -m json.tool ~/.cursor/mcp.json > /dev/null && echo OK
  ```
- **Docker daemon is not running**:
  ```bash
  docker info > /dev/null && echo OK
  ```
- **Image pull failed (no network or GHCR rate-limited)**:
  ```bash
  docker pull ghcr.io/sooperset/mcp-atlassian:latest
  ```

## 2. Authentication errors (401 / 403)

Symptom: agent says it cannot fetch Jira, or `docker logs
mcp-atlassian` shows `401 Unauthorized` / `403 Forbidden`.

Test the token directly:

```bash
JIRA_TOKEN='paste-your-token'
curl -sS -o /dev/null -w '%{http_code}\n' \
  -H "Authorization: Bearer $JIRA_TOKEN" \
  https://jira.nutanix.com/rest/api/2/myself
```

- `200` → token works; the problem is in `mcp.json` (typo, whitespace,
  wrong env var).
- `401`/`403` → token is invalid or expired. Regenerate it in Jira →
  Profile → Personal Access Tokens.

Repeat the same probe for Confluence:

```bash
CONF_TOKEN='paste-your-token'
curl -sS -o /dev/null -w '%{http_code}\n' \
  -H "Authorization: Bearer $CONF_TOKEN" \
  https://confluence.eng.nutanix.com:8443/rest/api/user/current
```

## 3. "Docker not found" or permission denied

Symptom: Cursor's MCP log shows `docker: command not found` or
`permission denied while trying to connect to the Docker daemon`.

Fix:

```bash
docker --version
# If missing: install Docker for your OS.

# If permission denied:
sudo usermod -aG docker "$USER"
# Then log out and back in (or reboot).
```

## 4. Container starts then immediately exits

Symptom: `docker ps -a` shows `mcp-atlassian` with `Exited (1) X
seconds ago`.

Inspect the last error:

```bash
docker logs mcp-atlassian 2>&1 | tail -100
```

Typical signals:

- `Missing CONFLUENCE_URL` / `Missing JIRA_URL` — the `-e VAR` flags
  in `args` and the matching keys in `env` must both be present. Don't
  delete either.
- `name "mcp-atlassian" is already in use` — a stale container exists:
  ```bash
  docker rm -f mcp-atlassian
  ```
  then restart Cursor.

## 5. Agent doesn't see Atlassian tools

Symptom: Container is running but the agent says it has no Jira tools.

Checks:

- Confirm the MCP server appears in Cursor: open Cursor settings →
  Features → MCP Servers. `mcp-atlassian` should be listed.
- If it's listed but greyed out, click it and look for the connection
  error message.
- Fully quit and reopen Cursor (Cmd+Q / right-click tray icon → Quit).
  Closing the window is not enough.

## 6. Slow first call after restart

Expected: the first Jira/Confluence call after restart can take 10–20
seconds while Docker spins the container up. Subsequent calls are
fast. Not a bug.

## 7. Behind a corporate proxy

If your machine requires a proxy to reach Jira/Confluence, add the
proxy env vars to the `env` block in `~/.cursor/mcp.json`:

```json
"env": {
  "HTTPS_PROXY": "http://proxy.example.com:3128",
  "HTTP_PROXY":  "http://proxy.example.com:3128",
  "NO_PROXY":    "localhost,127.0.0.1"
}
```

Mirror them as `-e HTTPS_PROXY -e HTTP_PROXY -e NO_PROXY` in `args`
so Docker passes them into the container. Restart Cursor.

## 8. Where to read MCP logs from Cursor itself

Cursor writes MCP startup logs separately from the container's stdout.
Open the **Output** panel in Cursor and select **MCP** in the
dropdown. Errors during config parsing or process spawn show up here,
not in `docker logs`.

## 9. Resetting from scratch

When in doubt, nuke and reinstall:

```bash
docker rm -f mcp-atlassian 2>/dev/null || true
docker pull ghcr.io/sooperset/mcp-atlassian:latest
# Re-check ~/.cursor/mcp.json against mcp.json.template in this skill.
# Fully quit and reopen Cursor.
```

If problems persist after all of the above, capture:

- Output of `docker ps -a --filter name=mcp-atlassian`
- Last 100 lines of `docker logs mcp-atlassian`
- Cursor's MCP output panel contents

…and share them with the person who distributed this skill.
