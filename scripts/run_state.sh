#!/usr/bin/env bash
# Manage per-issue run state under runs/<ISSUE>/state.yaml
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RUNS="$ROOT/runs"

usage() {
  echo "Usage: $0 init|get|set|clear <ISSUE-KEY> [key=value ...]"
  exit 1
}

cmd="${1:-}"
issue="${2:-}"
[[ -n "$cmd" && -n "$issue" ]] || usage

dir="$RUNS/$issue"
state="$dir/state.yaml"

init_state() {
  mkdir -p "$dir"
  if [[ ! -f "$state" ]]; then
    cat >"$state" <<EOF
issue: "$issue"
phase: triage-jira
status: in_progress
outcome: ""
component: ""
repo: ""
branch: ""
forge: ""
runtime: ""
ssh_target: ""
workspace: ""
worktree_path: ""
scratch_dir: ""
wb_work_name: ""
cr_or_pr_url: ""
ci_url: ""
notes: ""
updated_at: "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
EOF
  fi
  echo "$state"
}

case "$cmd" in
  init)
    init_state
    ;;
  get)
    [[ -f "$state" ]] || { echo "missing $state" >&2; exit 1; }
    cat "$state"
    ;;
  set)
    init_state >/dev/null
    shift 2
    for kv in "$@"; do
      key="${kv%%=*}"
      val="${kv#*=}"
      # Portable-ish in-place update for simple top-level keys
      if grep -q "^${key}:" "$state"; then
        sed -i "s|^${key}:.*|${key}: \"${val}\"|" "$state"
      else
        echo "${key}: \"${val}\"" >>"$state"
      fi
    done
    sed -i "s|^updated_at:.*|updated_at: \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"|" \
      "$state"
    cat "$state"
    ;;
  clear)
    if [[ -d "$dir" ]]; then
      rm -rf "$dir"
      echo "cleared $dir"
    else
      echo "nothing to clear for $issue"
    fi
    ;;
  *)
    usage
    ;;
esac
