# Troubleshooting `gerrit` MCP (nugerrit)

Read this when the main workflow in `SKILL.md` reports a failure.
Diagnose by reading evidence first (curl probes, the server's stderr,
Cursor's MCP panel, config validation) before changing anything.

Unlike the Atlassian MCP (Docker) and Sourcegraph MCP (remote HTTP),
the Gerrit MCP server runs **locally over stdio** from a Python venv
launched by Cursor. "Running / not running" therefore means "Cursor
successfully spawned the Python process and got an MCP handshake on
stdout".

## 1. Cursor says the `gerrit` server is not connected

Symptom: in Cursor → Settings → Features → MCP Servers, `gerrit` is
missing, greyed out, or shows a connection error.

Diagnose, in order:

```bash
python3 -m json.tool ~/.cursor/mcp.json > /dev/null && echo OK
```

If that prints a parse error, fix the JSON and restart Cursor.

Then run the server the way Cursor will, to surface any startup
error directly:

```bash
GERRIT_CONFIG_PATH=~/.cursor/mcp-servers/gerrit-mcp-server/gerrit_config.json \
PYTHONPATH=~/.cursor/mcp-servers/gerrit-mcp-server/ \
~/.cursor/mcp-servers/gerrit-mcp-server/.venv/bin/python \
~/.cursor/mcp-servers/gerrit-mcp-server/gerrit_mcp_server/main.py stdio \
< /dev/null
```

The process should sit silently waiting for stdin (no traceback). Hit
Ctrl-C. A traceback here is the real error — usually one of:

- `ModuleNotFoundError`: `PYTHONPATH` env var is wrong in
  `~/.cursor/mcp.json`, or the venv was not built.
- `FileNotFoundError: gerrit_config.json`: `GERRIT_CONFIG_PATH` is
  wrong or the file does not exist.
- `SyntaxError: f-string: ...`: you're on Python 3.11 but the 3.12
  f-string patches in `SKILL.md` Step 3 were skipped — re-apply them.

If the standalone run works but Cursor still fails, fully quit Cursor
(closing the window is not enough) and reopen. Open Cursor's
**Output** panel and select **MCP** in the dropdown — startup errors
appear there.

## 2. Authentication errors (401 / 403)

Symptom: agent says it cannot run Gerrit tools, or the MCP output
shows `401 Unauthorized` / `403 Forbidden` from
`nugerrit.ntnxdpro.com`.

Test credentials directly:

```bash
NUGERRIT_USER='your-username'
NUGERRIT_PW='your-http-password'
curl -sS -o /dev/null -w '%{http_code}\n' \
  -u "$NUGERRIT_USER:$NUGERRIT_PW" \
  https://nugerrit.ntnxdpro.com/a/accounts/self
```

- `200` → credentials work; the problem is in `gerrit_config.json`
  (typo in username, password copied with leading/trailing whitespace,
  wrong host URL).
- `401`/`403` → password is invalid or expired. Regenerate it at
  `https://nugerrit.ntnxdpro.com/settings/#HTTPCredentials` and
  update `gerrit_config.json` (preserve `chmod 600`).
- `404` against `/a/accounts/self` (note the `/a/`): you hit the
  unauthenticated endpoint by mistake — re-add the `/a/`.

Confirm the `gerrit_config.json` the server actually loads:

```bash
cat ~/.cursor/mcp-servers/gerrit-mcp-server/gerrit_config.json | \
  python3 -m json.tool
```

Expected: `authentication.type == "http_basic"`, `username` matches
the one in the curl probe, `auth_token` is not the literal
`PASTE_YOUR_NUGERRIT_HTTP_PASSWORD_HERE`.

## 3. Wrong gerrit host gets used

Symptom: tools run but hit a different Gerrit instance, or return
`unknown host`.

`gerrit_config.json` has two relevant keys:

- `default_gerrit_base_url`: used when a tool is called without an
  explicit URL argument.
- Each entry in `gerrit_hosts[]` has `external_url` (and optionally
  `internal_url`). The server matches incoming URLs against these.

For nugerrit, both should be `https://nugerrit.ntnxdpro.com/` (with
the trailing slash). Mismatches cause silent fallbacks.

## 4. TLS / certificate errors

Symptom: server traceback or `curl` shows `x509: certificate signed
by unknown authority` or `SSL_ERROR_*` against
`nugerrit.ntnxdpro.com`.

This means your machine doesn't trust the corporate CA that signs
`*.ntnxdpro.com`. Fix at the OS trust store level — do **not** add
`--insecure` to the server.

- Linux (RHEL/CentOS/Rocky/AlmaLinux): drop the Nutanix root CA PEM
  into `/etc/pki/ca-trust/source/anchors/` and run
  `sudo update-ca-trust`.
- Linux (Debian/Ubuntu): drop the PEM into
  `/usr/local/share/ca-certificates/` (rename to `.crt`) and run
  `sudo update-ca-certificates`.
- macOS: import the Nutanix root CA via Keychain Access → System →
  Certificates and mark it "Always Trust".

The server shells out to `curl`, which picks up the OS trust store
on the next launch. Restart Cursor afterwards.

## 5. Behind a corporate proxy

If your machine requires a proxy to reach nugerrit, the server's
`curl` invocations honor the standard `HTTP_PROXY`, `HTTPS_PROXY`,
and `NO_PROXY` env vars of the launching process (Cursor).

Probe whether the proxy is the problem:

```bash
HTTPS_PROXY=http://proxy.example.com:3128 \
curl -sS -o /dev/null -w '%{http_code}\n' \
  -u "$NUGERRIT_USER:$NUGERRIT_PW" \
  https://nugerrit.ntnxdpro.com/a/accounts/self
```

If that succeeds but Cursor still fails, Cursor is being launched
without your proxy env. Either:

- Launch Cursor from a terminal where the variables are exported, or
- Add them to the `env` block of the `gerrit` entry in
  `~/.cursor/mcp.json` so they flow to the child process.

## 6. Agent doesn't see Gerrit tools

Symptom: MCP panel says `gerrit` is connected, but the agent claims
it has no Gerrit tools.

Checks:

- Confirm the server name is exactly `gerrit` (the key in
  `mcpServers`). The tool names the agent sees include the server
  name, so a typo here will mask the tools.
- Fully quit and reopen Cursor. Cursor caches tool lists per session.
- Open a fresh chat — older chats may not have refreshed their tool
  list.
- Confirm the server actually advertises tools: in the standalone
  run from §1, the process must reach the MCP handshake without
  exiting. If it exits immediately, it's still failing startup.

## 7. `SyntaxError: f-string: ...` at startup

Symptom: standalone run in §1 fails immediately with
`SyntaxError: f-string: expecting '}'` or `f-string: unmatched '['`
inside `gerrit_mcp_server/main.py`.

Cause: upstream uses Python 3.12-only nested same-type quotes in
f-strings. You're on Python 3.11.

Fix: re-run the three `sed` patches from `SKILL.md` Step 3, then
restart Cursor. Alternatively, install Python 3.12 and rebuild the
venv:

```bash
cd ~/.cursor/mcp-servers/gerrit-mcp-server
rm -rf .venv build dist
python3.12 -m venv .venv
./build-gerrit.sh
```

## 8. `requires-python = ">=3.12"` blocks the build

Symptom: `./build-gerrit.sh` fails with
`Because the current Python version (3.11.x) does not satisfy
Python>=3.12 ...`.

Cause: upstream `pyproject.toml` declares `>=3.12` even though the
runtime works on `>=3.11` after the f-string patches in §7.

Fix:

```bash
sed -i 's/requires-python = ">=3.12"/requires-python = ">=3.11"/' \
  ~/.cursor/mcp-servers/gerrit-mcp-server/pyproject.toml
```

Then re-run Step 3 of `SKILL.md`.

## 9. Resetting from scratch

When in doubt:

1. Generate a fresh HTTP password in nugerrit (and delete the old
   one).
2. Replace the value in `gerrit_config.json` (`chmod 600` preserved).
3. Rebuild the venv:

   ```bash
   cd ~/.cursor/mcp-servers/gerrit-mcp-server
   rm -rf .venv build dist requirements.txt
   # then re-run Step 3 of SKILL.md
   ```

4. `python3 -m json.tool ~/.cursor/mcp.json > /dev/null && echo OK`
5. Fully quit and reopen Cursor.
6. Re-run Steps 6–8 of `SKILL.md`.

If problems persist after all of the above, capture:

- HTTP status from the curl probe in §2
- The standalone-run traceback from §1
- Cursor's MCP output panel contents
- The redacted `gerrit` block from `~/.cursor/mcp.json` and the
  redacted `gerrit_config.json` (replace any tokens with `***`)

…and share them with the person who distributed this skill.
