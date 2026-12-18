#!/bin/sh
# Restart Flow services on the target PC after a build/install.
set -eu

SCRIPT_DIR=$(unset CDPATH; cd "$(dirname -- "$0")" && pwd)

if ! PC_TARGET=$("$SCRIPT_DIR/resolve_pc_target.sh"); then
  echo "Set FLOW_PC_SSH_TARGET=nutanix@<PC_IP>, FLOW_PC_IP=<PC_IP>," >&2
  echo "or pc.ssh_target in config/user.local.yaml." >&2
  exit 2
fi

run_ssh() {
  if [ -n "${SSHPASS:-}" ]; then
    sshpass -e ssh -o StrictHostKeyChecking=no \
      -o UserKnownHostsFile=/dev/null "$@"
  else
    ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "$@"
  fi
}

if [ -n "${SSHPASS:-}" ] && ! command -v sshpass >/dev/null 2>&1; then
  echo "SSHPASS is set but sshpass is not installed." >&2
  exit 127
fi

GENESIS=${FLOW_PC_GENESIS:-/usr/local/nutanix/cluster/bin/genesis}
CLUSTER=${FLOW_PC_CLUSTER:-/usr/local/nutanix/cluster/bin/cluster}

run_ssh "$PC_TARGET" "$GENESIS" stop flow cadmus microseg
run_ssh "$PC_TARGET" "$CLUSTER" start
