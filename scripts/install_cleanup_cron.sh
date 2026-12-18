#!/usr/bin/env bash
# Install/remove the nightly cleanup-local cron entry.
set -euo pipefail

REAL_HOME="$(getent passwd "$(id -u)" 2>/dev/null | cut -d: -f6)"
[[ -n "$REAL_HOME" ]] || REAL_HOME="${HOME:-}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STATE_DIR="${AGENT_CLEANUP_STATE_DIR:-$REAL_HOME/.local/state/agent-playbooks}"
SCHEDULE="${AGENT_CLEANUP_CRON_SCHEDULE:-17 2 * * *}"
MARKER="# agent-playbooks:cleanup-local"
DRY_RUN=0
UNINSTALL=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --schedule)
      [[ $# -ge 2 ]] || { echo "--schedule requires a value" >&2; exit 2; }
      SCHEDULE="$2"
      shift 2
      ;;
    --uninstall) UNINSTALL=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help)
      cat <<'EOF'
Usage: install_cleanup_cron.sh [--schedule '<cron expr>'] [--dry-run] [--uninstall]

Installs one cron entry that runs cleanup_local_cron.sh --auto once
nightly (2:17 AM by default). The runner reconciles local bug artifacts
and checks storage pressure.
EOF
      exit 0
      ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

mkdir -p "$STATE_DIR"
line="$SCHEDULE $ROOT/scripts/cleanup_local_cron.sh --auto >> $STATE_DIR/cleanup-cron.out 2>&1 $MARKER"
current="$(crontab -l 2>/dev/null || true)"
filtered="$(printf '%s\n' "$current" | grep -vF "$MARKER" || true)"

if [[ "$UNINSTALL" -eq 1 ]]; then
  new="$filtered"
elif [[ -n "$filtered" ]]; then
  new="$filtered
$line"
else
  new="$line"
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
  printf '%s\n' "$new"
  exit 0
fi

printf '%s\n' "$new" | crontab -
if [[ "$UNINSTALL" -eq 1 ]]; then
  echo "Removed cleanup-local cron entry."
else
  echo "Installed: $line"
fi
