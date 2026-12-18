#!/usr/bin/env bash
# Check expected CLIs; nudge user if missing.
set -euo pipefail

missing=0
for cmd in "$@"; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "MISSING: $cmd — please install so later runs are faster."
    missing=1
  else
    echo "OK: $cmd ($(command -v "$cmd"))"
  fi
done
exit "$missing"
