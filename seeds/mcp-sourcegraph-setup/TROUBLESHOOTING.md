# Troubleshooting `sourcegraph` MCP

Read this when the main workflow in `SKILL.md` reports a failure.
Diagnose by reading evidence first (HTTP probes, Cursor MCP panel,
config validation) before changing anything.

Unlike the Atlassian MCP, there is no local container here — the
Sourcegraph MCP server runs inside the Sourcegraph instance. So
"running / not running" is checked over HTTP, not via Docker.

## 1. Cursor says the `sourcegraph` server is not connected

Symptom: in Cursor → Settings → Features → MCP Servers, `sourcegraph`
is missing, greyed out, or shows a connection error.

Diagnose:

```bash
python3 -m json.tool ~/.cursor/mcp.json > /dev/null && echo OK
```

If that prints a parse error, fix the JSON (commas, quotes, braces)
and restart Cursor.

If the JSON is valid, fully quit Cursor (close window is not enough)
and reopen.

Cursor writes MCP startup logs separately. Open the **Output** panel
in Cursor and select **MCP** in the dropdown — errors during config
parsing or HTTP handshake show up here.

## 2. Authentication errors (401 / 403)

Symptom: agent says it cannot run Sourcegraph search, or Cursor's MCP
output shows `401 Unauthorized` / `403 Forbidden` from
`sourcegraph.ntnxdpro.com`.

Test the token directly:

```bash
SG_TOKEN='paste-your-token'
curl -sS -o /dev/null -w '%{http_code}\n' \
  -H "Authorization: token $SG_TOKEN" \
  https://sourcegraph.ntnxdpro.com/.api/mcp
```

- `200`, `204`, `405` (Method Not Allowed for GET) → token works; the
  problem is in `mcp.json` (typo, wrong key, wrong header format).
- `401`/`403` → token is invalid, expired, or lacks scope.
  Regenerate it in Sourcegraph → Settings → Access tokens.

Also probe a basic Sourcegraph API endpoint to confirm the token is
valid for the instance at all:

```bash
curl -sS -o /dev/null -w '%{http_code}\n' \
  -H "Authorization: token $SG_TOKEN" \
  https://sourcegraph.ntnxdpro.com/.api/graphql \
  -X POST -H "Content-Type: application/json" \
  -d '{"query":"{ currentUser { username } }"}'
```

`200` here with a valid token confirms instance-level access.

## 3. Header format mismatch

Symptom: `401` even though the same token works in the Sourcegraph web
UI / CLI.

Sourcegraph expects:

```
Authorization: token <YOUR_TOKEN>
```

**Not** `Bearer <YOUR_TOKEN>`. Check `~/.cursor/mcp.json`:

```json
"headers": {
  "Authorization": "token YOUR_TOKEN_HERE"
}
```

The literal word `token`, a single space, then the token. No quotes
around the token value inside the header string.

## 4. TLS / certificate errors

Symptom: Cursor's MCP output shows `x509: certificate signed by
unknown authority` or `SSL_ERROR_*` against `sourcegraph.ntnxdpro.com`.

This usually means your machine doesn't trust the corporate CA that
signs `*.ntnxdpro.com`. Fix at the OS trust store level (don't disable
TLS verification):

- macOS: import the Nutanix root CA via Keychain Access → System →
  Certificates and mark it "Always Trust".
- Linux (Debian/Ubuntu): drop the PEM into
  `/usr/local/share/ca-certificates/` and run
  `sudo update-ca-certificates`.
- Linux (RHEL/CentOS): drop the PEM into
  `/etc/pki/ca-trust/source/anchors/` and run `sudo update-ca-trust`.

Restart Cursor after updating the trust store.

## 5. Behind a corporate proxy

If your machine requires a proxy to reach Sourcegraph, Cursor needs to
know about it. Set the proxy at the OS / Cursor settings level — the
HTTP MCP transport in Cursor picks up the standard `HTTPS_PROXY`,
`HTTP_PROXY`, and `NO_PROXY` environment variables of the Cursor
process.

Probe whether the proxy is the problem:

```bash
HTTPS_PROXY=http://proxy.example.com:3128 \
curl -sS -o /dev/null -w '%{http_code}\n' \
  -H "Authorization: token $SG_TOKEN" \
  https://sourcegraph.ntnxdpro.com/.api/mcp
```

If that succeeds but Cursor still fails, Cursor is being launched
without your proxy env. Launch it from a terminal where the variables
are exported, or set them in your shell's login profile and restart
the session.

## 6. Agent doesn't see Sourcegraph tools

Symptom: MCP panel says `sourcegraph` is connected, but the agent
claims it has no Sourcegraph tools.

Checks:

- Confirm the server is actually `sourcegraph` (the key in
  `mcpServers`). The tool names the agent sees include the server
  name, so a typo here will mask the tools.
- Fully quit and reopen Cursor. Cursor caches tool lists per session.
- Open a fresh chat — older chats may not have refreshed their tool
  list.

## 7. Search returns nothing

Symptom: tools are listed and queries run, but every result is empty.

- Confirm the token's owner has access to the repos in question (try
  searching for the same term in the Sourcegraph web UI while logged
  in as the same account).
- Some repos may be indexed only in a private / restricted scope on
  the Sourcegraph instance — that's an instance-level permission, not
  an MCP problem.

## 8. Resetting from scratch

When in doubt:

1. Generate a fresh access token in Sourcegraph (and delete the old one).
2. Replace the value in `~/.cursor/mcp.json`.
3. `python3 -m json.tool ~/.cursor/mcp.json > /dev/null && echo OK`
4. Fully quit and reopen Cursor.
5. Re-run Steps 4–6 of `SKILL.md`.

If problems persist after all of the above, capture:

- HTTP status + body from the `curl` probes in §2
- Cursor's MCP output panel contents
- The redacted `sourcegraph` block from `~/.cursor/mcp.json`
  (replace the token with `***`)

…and share them with the person who distributed this skill.
