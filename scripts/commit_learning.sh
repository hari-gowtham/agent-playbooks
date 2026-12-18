#!/usr/bin/env bash
# Auto-commit non-secret learnings after a successful discovery.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

msg="${1:-chore(learnings): update durable knowledge}"

# Refuse if staged/secret paths present
if git status --porcelain | grep -Ei 'secret|mcp\.local' >/dev/null; then
  echo "Refusing to commit: secret-looking paths present." >&2
  echo "Unstage/remove them; secrets must stay gitignored." >&2
  exit 1
fi

git add learnings/ config/mcp.json.template
# Ensure secrets never staged even if ignore failed
git reset -q -- 'learnings/**/secrets.local.yaml' 2>/dev/null || true
git reset -q -- 'learnings/**/mcp.secrets.local.yaml' 2>/dev/null || true
git reset -q -- 'learnings/**/*.secrets.yaml' 2>/dev/null || true
git reset -q -- 'config/mcp.local.json' 2>/dev/null || true

if git diff --cached --quiet; then
  echo "No non-secret learning changes to commit."
  exit 0
fi

git commit -m "$msg"
echo "Committed learnings."
