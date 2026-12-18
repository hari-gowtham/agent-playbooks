#!/bin/sh
# Build Flow/Atlas packages in the selected workspace.
set -eu

PATH="$HOME/.local/bin:$PATH"
export PATH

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

if ! command -v xgear >/dev/null 2>&1; then
  echo "xgear is not found on PATH: $PATH" >&2
  exit 127
fi
XGEAR_BIN=$(command -v xgear)

cd "$FLOW_WORKSPACE"
"$XGEAR_BIN" make BUILDSTREAM=1 TEST_WITH_PYTHON3=1 \
  -j32 all_pydeps
"$XGEAR_BIN" make BUILDSTREAM=1 TEST_WITH_PYTHON3=1 \
  package-egg
"$XGEAR_BIN" make
