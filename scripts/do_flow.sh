#!/bin/sh
# Build Flow/Atlas, install the wheels on a PC, and restart services.
set -eu

usage() {
  cat <<'EOF'
Usage: do_flow.sh [--dry-run] [--help]

Build Flow/Atlas wheels in FLOW_WORKSPACE, copy and install them on
the target PC, then restart Flow services.

Environment:
  FLOW_WORKSPACE       Flow checkout (default: current tree, then ~/main)
  FLOW_PC_SSH_TARGET   SSH target, e.g. nutanix@192.0.2.10
  FLOW_PC_IP           PC host/IP when FLOW_PC_SSH_TARGET is unset
  FLOW_PC_USER         SSH user for FLOW_PC_IP (default: nutanix)
  SSHPASS              Optional password used through sshpass -e

If no PC environment variable is set, the target comes from
pc.ssh_target in config/user.local.yaml.
EOF
}

dry_run=false
while [ "$#" -gt 0 ]; do
  case "$1" in
    -n|--dry-run)
      dry_run=true
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

SCRIPT_DIR=$(unset CDPATH; cd "$(dirname -- "$0")" && pwd)

if [ -z "${FLOW_WORKSPACE:-}" ]; then
  if [ -f "$PWD/Makefile" ] && [ -d "$PWD/flow_server" ]; then
    FLOW_WORKSPACE=$PWD
  elif [ -f "$HOME/main/Makefile" ] && \
       [ -d "$HOME/main/flow_server" ]; then
    FLOW_WORKSPACE=$HOME/main
  else
    FLOW_WORKSPACE=$PWD
  fi
fi

if [ ! -f "$FLOW_WORKSPACE/Makefile" ] || \
   [ ! -d "$FLOW_WORKSPACE/flow_server" ]; then
  echo "Not a Flow workspace: $FLOW_WORKSPACE" >&2
  echo "Set FLOW_WORKSPACE to the Flow checkout or run from it." >&2
  exit 2
fi

if ! FLOW_PC_SSH_TARGET=$("$SCRIPT_DIR/resolve_pc_target.sh"); then
  echo "Set FLOW_PC_SSH_TARGET=nutanix@<PC_IP>, FLOW_PC_IP=<PC_IP>," >&2
  echo "or pc.ssh_target in config/user.local.yaml." >&2
  exit 2
fi

export FLOW_WORKSPACE FLOW_PC_SSH_TARGET

if [ "$dry_run" = true ]; then
  printf 'Flow workspace: %s\n' "$FLOW_WORKSPACE"
  printf 'PC target: %s\n' "$FLOW_PC_SSH_TARGET"
  printf 'Steps:\n'
  printf '  %s/make_flow.sh\n' "$SCRIPT_DIR"
  printf '  %s/scp_pc.sh\n' "$SCRIPT_DIR"
  printf '  %s/restart_pc.sh\n' "$SCRIPT_DIR"
  exit 0
fi

cd "$FLOW_WORKSPACE"
sh "$SCRIPT_DIR/make_flow.sh"
sh "$SCRIPT_DIR/scp_pc.sh"
sh "$SCRIPT_DIR/restart_pc.sh"
