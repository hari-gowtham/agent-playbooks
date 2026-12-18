#!/usr/bin/env bash
# Check local MCP prerequisites; nudge with setup seed paths.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SECRETS="$ROOT/learnings/runtime/mcp.secrets.local.yaml"
missing=0

echo "Playbooks root: $ROOT"
echo "Secrets file (gitignored): $SECRETS"

if [[ ! -f "$SECRETS" ]]; then
  echo "MISSING: $SECRETS"
  echo "  Create it from your MCP tokens (never commit)."
  missing=1
else
  echo "OK: mcp.secrets.local.yaml present"
fi

if command -v docker >/dev/null 2>&1; then
  echo "OK: docker ($(command -v docker))"
else
  echo "MISSING: docker (needed for mcp-atlassian)"
  echo "  Setup: $ROOT/seeds/mcp-atlassian-setup/SKILL.md"
  missing=1
fi

GERRIT_VENV="$HOME/.cursor/mcp-servers/gerrit-mcp-server/.venv/bin/python"
if [[ -x "$GERRIT_VENV" ]]; then
  echo "OK: gerrit-mcp-server venv"
else
  echo "MISSING: gerrit-mcp-server venv at $GERRIT_VENV"
  echo "  Setup: $ROOT/seeds/mcp-nugerrit-setup/SKILL.md"
  missing=1
fi

if [[ -f "$HOME/.cursor/mcp.json" ]]; then
  echo "OK: ~/.cursor/mcp.json exists (Cursor)"
else
  echo "MISSING: ~/.cursor/mcp.json"
  echo "  Template: $ROOT/config/mcp.json.template"
  echo "  Setup seeds under $ROOT/seeds/mcp-*-setup/"
  missing=1
fi

if [[ -e "$HOME/.config/nutanix-harness/mcp.json" ]] || \
   [[ -e "$HOME/.config/opencode/opencode.json" ]]; then
  echo "OK: OpenCode/harness config path present"
else
  echo "NOTE: OpenCode harness MCP override not found;"
  echo "  see playbooks/ensure-mcp.md for wiring."
fi

echo
echo "Agent-side: also verify live tools (jira_get_issue,"
echo "keyword_search, query_changes). If absent in-session,"
echo "follow playbooks/ensure-mcp.md and the setup seeds."

exit "$missing"
