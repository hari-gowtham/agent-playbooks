#!/usr/bin/env bash
# Helper: remind/commit review catalog after an agent updated it.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

catalog_yaml="learnings/review/comments-catalog.yaml"
catalog_md="learnings/review/comments-catalog.md"

# Thin fix: don't hard-fail when catalog files are missing — warn and delegate to commit_learning
# (which will create them via the caller's edits). This avoids breaking
# review flows when the catalog was moved or not yet initialized.
if [[ ! -f "$catalog_yaml" || ! -f "$catalog_md" ]]; then
  echo "WARN: Missing $catalog_yaml or $catalog_md — committing whatever learnings/ changed" >&2
  # fall through to commit_learnings which handles missing gracefully
else
  # verify catalogs have at least header changes before committing — commit_learning will no-op if clean
  :
fi

exec "$ROOT/scripts/commit_learning.sh" \
  "${1:-chore(learnings): review comment patterns}"
