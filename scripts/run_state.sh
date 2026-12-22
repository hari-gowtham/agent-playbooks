#!/usr/bin/env bash
# Manage per-issue run state under runs/<ISSUE>/state.yaml
# Canonical schema (resume/handoff contract):
#   issue, phase, status, outcome, component, repo, branch, forge,
#   runtime, ssh_target, workspace, worktree_path, scratch_dir,
#   wb_work_name, cr_or_pr_url, ci_url, notes, updated_at
#
# Canon rules (enforced by validate):
#   phase: triage-jira | map-repo-runtime | root-cause | reproduce
#          | unblock-cluster | implement-ut | self-code-review
#          | patch-deploy | verify-fix | forge-submit | check-ci
#          | address-comments | update-jira | cleanup-local | design*
#          (* legacy; prefer triage-jira/root-cause)
#   status: in_progress | done | abandoned  (done = terminal, not yet cleared)
#   forge: "" | nugerrit | github
#   repo:  "" | main | ntnx-api-flow | ntnx-api-prism-service-parent
#          | ntnx-api-prism-service | flow-container-security
#          | ahv-nutanix-network-stats | ahv | flow-network-ingestion-service
#          (legacy: flow-master/networking-master/ntnxdb-master as repo → normalize to main)
#   branch: "" | flow-master | networking-master | ntnxdb-master
#           | <per-issue work branch> (see below)
#   Notes on repo/branch:
#     - For main-owned components repo is always "main"; branch is the
#       base branch (flow-master/networking-master/ntnxdb-master).
#     - The git worktree branch (<ISSUE>-<slug>) is NOT stored in
#       branch; it is implied by worktree_path/workspace. Storing it
#       in branch is a legacy drift that validate will warn on.
#   runtime: "" | cmsp_pc | smsp | smsp_kratos | iz0 | iz0_flow_central | iz | iz_flow | code-only
#   outcome: "" | product_bug_needing_code | no_code_change
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RUNS="$ROOT/runs"

CANONICAL_PHASES="triage-jira map-repo-runtime root-cause reproduce unblock-cluster implement-ut self-code-review patch-deploy verify-fix forge-submit check-ci address-comments update-jira cleanup-local design"
CANONICAL_STATUS="in_progress done abandoned"
CANONICAL_FORGE="nugerrit github"
CANONICAL_REPO="main ntnx-api-flow ntnx-api-prism-service-parent ntnx-api-prism-service flow-container-security ahv-nutanix-network-stats ahv flow-network-ingestion-service"
CANONICAL_BRANCH="flow-master networking-master ntnxdb-master"
LEGACY_REPO_ALIASES="flow-master networking-master ntnxdb-master"

usage() {
  echo "Usage: $0 init|get|set|clear|validate|repair <ISSUE-KEY> [key=value ...]"
  echo "  validate <ISSUE>  — check state.yaml against canonical schema; exits 1 on error"
  echo "  repair <ISSUE>    — normalize known drift (forge/repo aliases) then validate"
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

# --- helpers for validate/repair ---

yaml_val() {
  local key="$1" file="$2"
  # extract quoted or unquoted scalar after "key: "
  grep -E "^${key}:" "$file" | head -1 | sed -E 's/^[^:]+:[[:space:]]*"?//; s/"[[:space:]]*$//; s/[[:space:]]*$//'
}

_in_list() {
  local needle="$1" list="$2"
  for item in $list; do [[ "$needle" == "$item" ]] && return 0; done
  return 1
}

validate_state() {
  local file="$1" strict="${2:-1}"
  local errors=0 warns=0

  [[ -f "$file" ]] || { echo "missing $file" >&2; return 1; }

  local phase forge repo branch status
  phase=$(yaml_val phase "$file")
  forge=$(yaml_val forge "$file")
  repo=$(yaml_val repo "$file")
  branch=$(yaml_val branch "$file")
  status=$(yaml_val status "$file")

  # phase must be canonical (design allowed with warn)
  if [[ -n "$phase" ]] && ! _in_list "$phase" "$CANONICAL_PHASES"; then
    echo "ERROR: phase '$phase' not in canonical list: $CANONICAL_PHASES" >&2; errors=$((errors+1))
  elif [[ "$phase" == "design" ]]; then
    echo "WARN: phase 'design' is legacy; prefer triage-jira/root-cause" >&2; warns=$((warns+1))
  fi

  # address-review is a common drift for address-comments
  if [[ "$phase" == "address-review" ]]; then
    echo "ERROR: phase 'address-review' drift — canonical is 'address-comments'" >&2; errors=$((errors+1))
  fi

  if [[ -n "$status" ]] && ! _in_list "$status" "$CANONICAL_STATUS"; then
    echo "ERROR: status '$status' not in $CANONICAL_STATUS" >&2; errors=$((errors+1))
  fi

  if [[ -n "$forge" ]] && ! _in_list "$forge" "$CANONICAL_FORGE"; then
    echo "ERROR: forge '$forge' not canonical; use nugerrit or github (empty allowed)" >&2; errors=$((errors+1))
    if [[ "$forge" == "nutanix_gerrit" ]]; then
      echo "  hint: normalize nutanix_gerrit -> nugerrit" >&2
    fi
  fi

  if [[ -n "$repo" ]] && ! _in_list "$repo" "$CANONICAL_REPO"; then
    if _in_list "$repo" "$LEGACY_REPO_ALIASES"; then
      echo "ERROR: repo '$repo' is legacy alias; canonical repo is 'main' with branch='$repo'" >&2; errors=$((errors+1))
    else
      echo "ERROR: repo '$repo' not in canonical list: $CANONICAL_REPO (empty allowed)" >&2; errors=$((errors+1))
    fi
  fi

  # branch: canonical branch or per-issue work branch (ISSUE-*). Both ok; warn if branch looks like repo alias without main repo
  if [[ -n "$branch" ]]; then
    if _in_list "$branch" "$CANONICAL_BRANCH"; then
      : # ok
    elif [[ "$branch" =~ ^([Ee][Nn][Gg]|[Pp][Rr]|[Ff][Ee][Aa][Tt])-[0-9]+ ]]; then
      # per-issue work branch stored in branch — drift, but not fatal
      echo "WARN: branch '$branch' looks like a work branch; canonical branch is the base (flow-master etc.); work branch is implied by worktree_path" >&2; warns=$((warns+1))
    elif [[ -z "$repo" && -n "$branch" ]]; then
      : # allow branch set before repo in some flows
    elif ! _in_list "$branch" "$CANONICAL_BRANCH" && [[ "$branch" != "" ]]; then
      # also treat slug-like branches (e.g. pr-123-review-fixes) as work-branch drift
      if [[ "$branch" =~ ^[a-z]+-[0-9]+- ]]; then
        echo "WARN: branch '$branch' looks like a work branch; canonical branch is the base (flow-master etc.); work branch is implied by worktree_path" >&2; warns=$((warns+1))
      else
        echo "WARN: branch '$branch' not in canonical base-branch list; if this is a work branch, move it out of state.branch" >&2; warns=$((warns+1))
      fi
    fi
  fi

  # repo/main consistency
  if [[ "$repo" == "main" && -n "$branch" ]]; then
    if ! _in_list "$branch" "$CANONICAL_BRANCH" && ! [[ "$branch" =~ ^(ENG|PR)- ]]; then
      echo "WARN: repo=main with unexpected branch '$branch'" >&2; warns=$((warns+1))
    fi
  fi

  # required keys present
  for k in issue phase status; do
    grep -q "^${k}:" "$file" || { echo "ERROR: missing required key '$k'" >&2; errors=$((errors+1)); }
  done

  if [[ $errors -gt 0 ]]; then
    echo "validate: $errors error(s), $warns warn(s) — NOT canonical" >&2
    return 1
  fi
  if [[ $warns -gt 0 ]]; then
    echo "validate: $warns warn(s) — canonical with warnings" >&2
  else
    echo "validate: OK — canonical" >&2
  fi
  return 0
}

repair_state() {
  local file="$1"
  [[ -f "$file" ]] || { echo "missing $file" >&2; return 1; }
  local forge repo phase
  forge=$(yaml_val forge "$file")
  repo=$(yaml_val repo "$file")
  phase=$(yaml_val phase "$file")

  # forge alias
  if [[ "$forge" == "nutanix_gerrit" ]]; then
    echo "repair: forge nutanix_gerrit -> nugerrit" >&2
    sed -i 's|^forge:.*|forge: "nugerrit"|' "$file"
  fi
  # phase alias
  if [[ "$phase" == "address-review" ]]; then
    echo "repair: phase address-review -> address-comments" >&2
    sed -i 's|^phase:.*|phase: "address-comments"|' "$file"
  fi
  # repo legacy alias -> main + branch
  if _in_list "$repo" "$LEGACY_REPO_ALIASES"; then
    local legacy_repo="$repo"
    echo "repair: repo $legacy_repo -> main, branch -> $legacy_repo (if branch empty)" >&2
    sed -i 's|^repo:.*|repo: "main"|' "$file"
    local cur_branch
    cur_branch=$(yaml_val branch "$file")
    # If branch currently holds a work branch (ENG-...), don't overwrite
    if [[ "$cur_branch" =~ ^(ENG|PR)- ]] || [[ -z "$cur_branch" ]]; then
      # ambiguous: legacy repo with work branch in branch field — keep work branch in branch but note
      # For ENG-1020711 style drift: repo=flow-master, branch=ENG-1020711-... -> repo should be main, branch should be flow-master
      if [[ "$cur_branch" =~ ^(ENG|PR)- ]]; then
        sed -i "s|^branch:.*|branch: \"${legacy_repo}\"|" "$file"
        # stash work branch in notes if not already there
        if ! grep -q "work_branch:" "$file"; then
          echo "repair: moved work branch '$cur_branch' out of branch; add to notes" >&2
          local notes
          notes=$(yaml_val notes "$file")
          # append safely
          sed -i "s|^notes:.*|notes: \"work_branch=${cur_branch}; ${notes}\"|" "$file"
        fi
      fi
    else
      sed -i "s|^branch:.*|branch: \"${legacy_repo}\"|" "$file"
    fi
  fi
  # normalize unquoted status drift (e.g. status: in_progress without quotes)
  sed -i -E 's/^status: in_progress$/status: "in_progress"/' "$file"
  sed -i -E 's/^status: done$/status: "done"/' "$file"
  sed -i "s|^updated_at:.*|updated_at: \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"|" "$file"
  cat "$file"
  validate_state "$file" 0 || true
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
  validate)
    validate_state "$state"
    ;;
  repair)
    repair_state "$state"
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
