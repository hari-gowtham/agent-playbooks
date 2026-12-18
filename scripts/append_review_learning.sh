#!/usr/bin/env bash
# Helper: remind/commit review catalog after an agent updated it.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

catalog_yaml="learnings/review/comments-catalog.yaml"
catalog_md="learnings/review/comments-catalog.md"

if [[ ! -f "$catalog_yaml" || ! -f "$catalog_md" ]]; then
  echo "Missing review catalog files under learnings/review/" >&2
  exit 1
fi

exec "$ROOT/scripts/commit_learning.sh" \
  "${1:-chore(learnings): review comment patterns}"
