#!/bin/sh
# Resolve the PC SSH target from the environment or user-local config.
set -eu

if [ -n "${FLOW_PC_SSH_TARGET:-}" ]; then
  printf '%s\n' "$FLOW_PC_SSH_TARGET"
  exit 0
fi

if [ -n "${FLOW_PC_IP:-}" ]; then
  printf '%s\n' "${FLOW_PC_USER:-nutanix}@${FLOW_PC_IP}"
  exit 0
fi

SCRIPT_DIR=$(unset CDPATH; cd "$(dirname -- "$0")" && pwd)
ROOT=$(unset CDPATH; cd "$SCRIPT_DIR/.." && pwd)
CONFIG=${FLOW_PC_CONFIG:-$ROOT/config/user.local.yaml}

if [ ! -f "$CONFIG" ]; then
  exit 1
fi

TARGET=$(awk '
  /^[[:space:]]*#/ { next }
  /^[^[:space:]#][^:]*:/ {
    section = $0
    sub(/:.*/, "", section)
    next
  }
  section == "pc" && /^[[:space:]]+ssh_target:/ {
    value = $0
    sub(/^[[:space:]]*ssh_target:[[:space:]]*/, "", value)
    sub(/[[:space:]]+#.*$/, "", value)
    gsub(/^"/, "", value)
    gsub(/"$/, "", value)
    gsub(/^[[:space:]]+/, "", value)
    gsub(/[[:space:]]+$/, "", value)
    print value
    exit
  }
' "$CONFIG")

if [ -n "$TARGET" ]; then
  printf '%s\n' "$TARGET"
  exit 0
fi

exit 1
