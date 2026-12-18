#!/bin/sh
# Copy Flow/Atlas wheels to a PC and install them in the Flow venv.
set -eu

FLOW_WORKSPACE=${FLOW_WORKSPACE:-$PWD}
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
run_scp() {
  if [ -n "${SSHPASS:-}" ]; then
    sshpass -e scp -o StrictHostKeyChecking=no \
      -o UserKnownHostsFile=/dev/null "$@"
  else
    scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "$@"
  fi
}

WHEEL_DIR=${FLOW_WHEEL_DIR:-$FLOW_WORKSPACE/build/.python3/nutanix}
SERVER_WHL_NAME=nutanix_flow_server-1.0.0-py3-none-any.whl
CLIENT_WHL_NAME=nutanix_flow_client-1.0.0-py3-none-any.whl
SERVER_WHL=${FLOW_SERVER_WHEEL:-$WHEEL_DIR/$SERVER_WHL_NAME}
CLIENT_WHL=${FLOW_CLIENT_WHEEL:-$WHEEL_DIR/$CLIENT_WHL_NAME}
REMOTE_HOME=${FLOW_PC_HOME:-}
if [ -z "$REMOTE_HOME" ]; then
  REMOTE_HOME=$(run_ssh "$PC_TARGET" "printf '%s' \"\$HOME\"")
fi
if [ -z "$REMOTE_HOME" ]; then
  echo "Could not determine the remote home on $PC_TARGET." >&2
  exit 1
fi
REMOTE_WHL_DIR=${FLOW_PC_WHEEL_DIR:-$REMOTE_HOME/flow_wheels}
REMOTE_PIP=${FLOW_PC_PIP:-$REMOTE_HOME/.venvs/flow/bin/pip3.9}

for wheel in "$SERVER_WHL" "$CLIENT_WHL"; do
  if [ ! -f "$wheel" ]; then
    echo "Missing wheel: $wheel" >&2
    exit 1
  fi
done

if [ -n "${SSHPASS:-}" ] && ! command -v sshpass >/dev/null 2>&1; then
  echo "SSHPASS is set but sshpass is not installed." >&2
  exit 127
fi

run_ssh "$PC_TARGET" mkdir -p "$REMOTE_WHL_DIR"
run_scp "$SERVER_WHL" "$PC_TARGET:$REMOTE_WHL_DIR/"
run_scp "$CLIENT_WHL" "$PC_TARGET:$REMOTE_WHL_DIR/"
run_ssh "$PC_TARGET" "$REMOTE_PIP" install \
  --disable-pip-version-check --force-reinstall --no-cache-dir \
  --no-index "$REMOTE_WHL_DIR/$(basename "$SERVER_WHL")"
run_ssh "$PC_TARGET" "$REMOTE_PIP" install \
  --disable-pip-version-check --force-reinstall --no-cache-dir \
  --no-index "$REMOTE_WHL_DIR/$(basename "$CLIENT_WHL")"
