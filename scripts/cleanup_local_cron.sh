#!/usr/bin/env bash
# Non-interactive runner for the cleanup-local skill.
#
# Safe by default: only removes artifacts for changes proven MERGED on
# Gerrit/GitHub. Never force-removes worktrees or branches. Also checks
# disk pressure and re-runs the same safe cleanup when thresholds are
# exceeded.
set -uo pipefail

REAL_HOME="$(getent passwd "$(id -u)" 2>/dev/null | cut -d: -f6)"
[[ -n "$REAL_HOME" ]] || REAL_HOME="${HOME:-}"
export HOME="$REAL_HOME"
export PATH="/usr/local/bin:/usr/bin:/bin:$HOME/.local/bin:$HOME/bin:${PATH:-}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${AGENT_CLEANUP_CONFIG:-$ROOT/config/cleanup.local.env}"
# shellcheck disable=SC1090
[[ -r "$CONFIG" ]] && source "$CONFIG"

MAX_USED_PCT="${AGENT_CLEANUP_MAX_USED_PCT:-90}"
MIN_FREE_GB="${AGENT_CLEANUP_MIN_FREE_GB:-20}"
CHECK_PATHS="${AGENT_CLEANUP_CHECK_PATHS:-$HOME}"
RECONCILE_HOURS="${AGENT_CLEANUP_RECONCILE_INTERVAL_HOURS:-24}"
STATE_DIR="${AGENT_CLEANUP_STATE_DIR:-$HOME/.local/state/agent-playbooks}"
LOG_FILE="${AGENT_CLEANUP_LOG_FILE:-$STATE_DIR/cleanup-cron.log}"
LOCK_FILE="$STATE_DIR/cleanup-cron.lock"
STAMP_FILE="$STATE_DIR/last-reconcile.epoch"
ALERT_FILE="$STATE_DIR/storage-pressure.alert"
GERRIT_CONFIG="${GERRIT_CONFIG:-$HOME/.cursor/mcp-servers/gerrit-mcp-server/gerrit_config.json}"

MODE="auto"
DRY_RUN=0
for arg in "$@"; do
  case "$arg" in
    --auto|--reconcile|--pressure-check) MODE="${arg#--}" ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help)
      cat <<'EOF'
Usage: cleanup_local_cron.sh [--auto|--reconcile|--pressure-check] [--dry-run]

  --auto            Nightly cron mode: reconcile once per day, and
                    immediately when a checked filesystem is under pressure.
  --reconcile       Check every local run and clean merged artifacts.
  --pressure-check  Clean only when storage thresholds are exceeded.
  --dry-run         Log decisions without deleting anything.

Environment (or config/cleanup.local.env):
  AGENT_CLEANUP_MAX_USED_PCT             default 90
  AGENT_CLEANUP_MIN_FREE_GB              default 20
  AGENT_CLEANUP_CHECK_PATHS              default $HOME
  AGENT_CLEANUP_RECONCILE_INTERVAL_HOURS default 24
EOF
      exit 0
      ;;
    *) echo "Unknown argument: $arg" >&2; exit 2 ;;
  esac
done

mkdir -p "$STATE_DIR" 2>/dev/null || true
if [[ -f "$LOG_FILE" ]] && [[ $(stat -c%s "$LOG_FILE" 2>/dev/null || echo 0) -gt 1048576 ]]; then
  mv -f "$LOG_FILE" "$LOG_FILE.1" 2>/dev/null || true
fi

log() {
  printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" | tee -a "$LOG_FILE" >&2
}

run_quiet() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    return 0
  fi
  "$@" >>"$LOG_FILE" 2>&1
}

for cmd in git jq curl flock stat df timeout; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log "ERROR: required command missing: $cmd"
    exit 1
  fi
done

exec 9>"$LOCK_FILE" || exit 1
if ! flock -n 9; then
  log "Another cleanup run is active; exiting."
  exit 0
fi

state_get() {
  local file="$1" key="$2" val
  val="$(sed -n "s/^${key}:[[:space:]]*//p" "$file" 2>/dev/null | head -n 1)"
  val="${val%$'\r'}"
  if [[ "${val:0:1}" == '"' && "${val: -1}" == '"' ]]; then
    val="${val:1:${#val}-2}"
  fi
  printf '%s' "$val"
}

is_base_branch() {
  case "${1:-}" in
    ""|main|master|flow-master|networking-master|ntnxdb-master) return 0 ;;
    *) return 1 ;;
  esac
}

known_repos() {
  {
    printf '%s\n' \
      "$HOME/main" \
      "$HOME/ahv" \
      "$HOME/ntnx-api-flow" \
      "$HOME/ntnx-api-prism-service" \
      "$HOME/flow-container-security" \
      "$HOME/flow-network-ingestion-service" \
      "$HOME/ahv-nutanix-network-stats"
    awk '
      /^[[:space:]]*(local_path|updates_local_path):/ {
        sub(/^[^:]*:[[:space:]]*/, "")
        sub(/[[:space:]]+#.*$/, "")
        print
      }
    ' "$ROOT/config/project-map.yaml" 2>/dev/null
    if [[ -r "$ROOT/config/project-map.local.yaml" ]]; then
      awk '
        /^[[:space:]]*path:/ {
          sub(/^[^:]*:[[:space:]]*/, "")
          sub(/[[:space:]]+#.*$/, "")
          print
        }
      ' "$ROOT/config/project-map.local.yaml" 2>/dev/null
    fi
  } | while IFS= read -r p; do
    p="${p%$'\r'}"
    p="${p#\"}"
    p="${p%\"}"
    p="${p/#~/$HOME}"
    [[ "$p" == /* ]] || continue
    if [[ -e "$p/.git" ]]; then
      printf '%s\n' "$p"
    fi
  done | sort -u
}

find_repo_for_worktree() {
  local target="$1" workspace="${2:-}" repo
  local -a repos=()
  mapfile -t repos < <(known_repos)
  for repo in "${repos[@]}" "$workspace"; do
    [[ -n "$repo" && -d "$repo" ]] || continue
    git -C "$repo" rev-parse --is-inside-work-tree >/dev/null 2>&1 || continue
    if git -C "$repo" worktree list --porcelain 2>/dev/null | \
        grep -Fxq "worktree $target"; then
      printf '%s\n' "$repo"
      return 0
    fi
  done
  return 1
}

ensure_scratch_ignored() {
  local repo="$1" common exclude
  common="$(git -C "$repo" rev-parse --git-common-dir 2>/dev/null)" || return 0
  [[ -n "$common" ]] || return 0
  case "$common" in
    /*) ;;
    *) common="$repo/$common" ;;
  esac
  exclude="$common/info/exclude"
  mkdir -p "$common/info" 2>/dev/null || return 0
  if [[ -f "$exclude" ]] && grep -qxF '.agent-tmp/' "$exclude" 2>/dev/null; then
    return 0
  fi
  printf '%s\n' '.agent-tmp/' >>"$exclude" 2>/dev/null || true
}

worktree_branch_for_path() {
  local repo="$1" target="$2"
  git -C "$repo" worktree list --porcelain 2>/dev/null | awk -v t="$target" '
    /^worktree / { wt=substr($0,10); br="" }
    /^branch / { br=substr($0,8); sub(/^refs\/heads\//, "", br) }
    /^$/ { if (wt==t) { print br; found=1; exit } }
    END { if (!found && wt==t) print br }
  '
}

gerrit_base() {
  jq -r '.default_gerrit_base_url // .gerrit_hosts[0].external_url // empty' \
    "$GERRIT_CONFIG" 2>/dev/null
}

gerrit_auth() {
  local base user token
  base="$(gerrit_base)"
  user="$(jq -r --arg b "$base" '
    [.gerrit_hosts[]? | select(.external_url==$b)][0].authentication.username //
    .gerrit_hosts[0].authentication.username // empty' "$GERRIT_CONFIG" 2>/dev/null)"
  token="$(jq -r --arg b "$base" '
    [.gerrit_hosts[]? | select(.external_url==$b)][0].authentication.auth_token //
    .gerrit_hosts[0].authentication.auth_token // empty' "$GERRIT_CONFIG" 2>/dev/null)"
  [[ -n "$user" && -n "$token" ]] || return 1
  printf '%s:%s' "$user" "$token"
}

gerrit_get() {
  local path="$1" base auth
  base="$(gerrit_base)"
  [[ -n "$base" ]] || return 2
  if auth="$(gerrit_auth)"; then
    curl -fsS -u "$auth" "${base%/}/a${path}" 2>>"$LOG_FILE"
  else
    curl -fsS "${base%/}${path}" 2>>"$LOG_FILE"
  fi
}

gerrit_query() {
  local q="$1" base auth
  base="$(gerrit_base)"
  [[ -n "$base" ]] || return 2
  if auth="$(gerrit_auth)"; then
    curl -fsS -u "$auth" --get --data-urlencode "q=$q" \
      --data-urlencode "n=50" "${base%/}/a/changes/" 2>>"$LOG_FILE"
  else
    curl -fsS --get --data-urlencode "q=$q" --data-urlencode "n=50" \
      "${base%/}/changes/" 2>>"$LOG_FILE"
  fi
}

gerrit_url_merged() {
  local url="$1" id json status
id="${url#*/+/}"
[[ "$id" != "$url" ]] || return 2
id="${id%%[!0-9]*}"
[[ -n "$id" ]] || return 2
  json="$(gerrit_get "/changes/$id/detail" | sed '1d')" || return 2
  status="$(jq -r '.status // empty' <<<"$json" 2>/dev/null)"
  [[ "$status" == "MERGED" ]]
}

gerrit_issue_merged() {
  local issue="$1" branch="${2:-}" json count open q
  q="message:$issue"
  if [[ -n "$branch" ]] && is_base_branch "$branch"; then
    q="$q branch:$branch"
  fi
  json="$(gerrit_query "$q status:merged" | sed '1d')" || return 2
  if is_base_branch "$branch"; then
    count="$(jq 'length' <<<"$json" 2>/dev/null)"
  else
    count="$(jq --arg b "$branch" '[.[] | select(.branch==$b)] | length' \
      <<<"$json" 2>/dev/null)"
  fi
  [[ "${count:-0}" -gt 0 ]] || return 1
  open="$(gerrit_query "$q status:open" | sed '1d' | \
    jq 'length' 2>/dev/null)"
  [[ "${open:-0}" -eq 0 ]]
}

github_url_merged() {
  local url="$1" json
  command -v gh >/dev/null 2>&1 || return 2
  json="$(gh pr view "$url" --json state,mergedAt 2>>"$LOG_FILE")" || return 2
  jq -e '((.state // "") | ascii_upcase == "MERGED") or
    ((.mergedAt // "") != "")' <<<"$json" >/dev/null 2>&1
}

github_repo_from_path() {
  local path="$1" url
  [[ -n "$path" && -d "$path" ]] || return 1
  url="$(git -C "$path" remote get-url origin 2>/dev/null)" || return 1
  case "$url" in
    git@github.com:*) url="${url#git@github.com:}" ;;
    https://github.com/*) url="${url#https://github.com/}" ;;
    ssh://git@github.com/*) url="${url#ssh://git@github.com/}" ;;
    *) return 1 ;;
  esac
  printf '%s' "${url%.git}"
}

github_issue_merged() {
  local issue="$1" repo="${2:-}" json open
  command -v gh >/dev/null 2>&1 || return 2
  [[ -n "$repo" ]] || return 2
  json="$(gh search prs "$issue" --repo "$repo" --merged --limit 20 \
    --json url,title,state,mergedAt 2>>"$LOG_FILE")" || return 2
  jq -e --arg issue "$issue" '
    ($issue | ascii_upcase) as $i |
    any(.[]; ((.title // "") | ascii_upcase) |
      test("(^|[^A-Z0-9-])" + $i + "([^A-Z0-9-]|$)"))
  ' <<<"$json" >/dev/null 2>&1 || return 1
  open="$(gh search prs "$issue" --repo "$repo" --state open --limit 20 \
    --json url,title 2>>"$LOG_FILE")" || return 2
  if jq -e --arg issue "$issue" '
    ($issue | ascii_upcase) as $i |
    any(.[]; ((.title // "") | ascii_upcase) |
      test("(^|[^A-Z0-9-])" + $i + "([^A-Z0-9-]|$)"))
  ' <<<"$open" >/dev/null 2>&1; then
    return 1
  fi
  return 0
}

merge_evidence() {
  local issue="$1" url="$2" forge="$3" branch="$4" workspace="${5:-}"
  local github_repo
  if [[ -n "$url" ]]; then
    case "$url" in
      *github.com*)
        github_url_merged "$url" && { echo "GitHub PR merged: $url"; return 0; }
        return 1
        ;;
      *gerrit*|*/+/*)
        gerrit_url_merged "$url" && { echo "Gerrit change merged: $url"; return 0; }
        return 1
        ;;
    esac
  fi
  case "$forge" in
    *gerrit*)
      gerrit_issue_merged "$issue" "$branch" &&
        { echo "Gerrit merged change found for $issue"; return 0; }
      ;;
    github)
      github_repo="$(github_repo_from_path "$workspace")" || return 1
      github_issue_merged "$issue" "$github_repo" &&
        { echo "GitHub merged PR found for $issue"; return 0; }
      ;;
  esac
  return 1
}

remove_scratch() {
  local issue="$1" handled_worktree="${2:-}" configured="${3:-}" legacy="${4:-}"
  local p rc=0
  local -a candidates=(
    "$HOME/tmp/$issue"
    "$HOME/agent-tmp/$issue"
  )
  [[ -n "$configured" ]] && candidates+=("$configured")
  if [[ -n "$legacy" && "$legacy" == "$issue"-* ]]; then
    candidates+=("$HOME/tmp/$legacy" "$HOME/agent-tmp/$legacy")
  fi
  local -A seen=()
  for p in "${candidates[@]}"; do
    [[ -z "${seen[$p]:-}" ]] || continue
    seen[$p]=1
    [[ -e "$p" || -L "$p" ]] || continue
    case "$p" in
      "$HOME/tmp/$issue"|"$HOME/agent-tmp/$issue") ;;
      "$HOME/tmp/$legacy"|"$HOME/agent-tmp/$legacy")
        [[ -n "$legacy" && "$legacy" == "$issue"-* ]] || continue
        ;;
      "$configured")
        [[ -n "$configured" ]] || continue
        case "$p" in
          "$HOME"/*) ;;
          *) continue ;;
        esac
        if [[ "$(basename "$p")" != "$issue" ]]; then
          log "  SKIP (scratch_dir is not issue-scoped): $p"
          rc=1
          continue
        fi
        ;;
      *) continue ;;
    esac
    if [[ -e "$p/.git" ]]; then
      if [[ -n "$handled_worktree" && "$p" == "$handled_worktree" ]]; then
        continue
      fi
      log "  SKIP (another git worktree/repo): $p"
      rc=1
      continue
    fi
    if [[ "$DRY_RUN" -eq 1 ]]; then
      log "  would remove scratch/build path: $p"
    else
      if rm -rf -- "$p"; then
        log "  removed scratch/build path: $p"
      else
        log "  FAILED to remove scratch/build path: $p"
        rc=1
      fi
    fi
  done
  return "$rc"
}

cleanup_issue() {
  local issue="$1" state="$2" evidence="$3"
  local workspace worktree branch scratch_dir legacy_scope="" worktree_branch repo="" failed=0
  workspace="$(state_get "$state" workspace)"
  worktree="$(state_get "$state" worktree_path)"
  branch="$(state_get "$state" branch)"
  scratch_dir="$(state_get "$state" scratch_dir)"
  worktree_branch=""

  if [[ -z "$worktree" && -n "$workspace" && -f "$workspace/.git" ]]; then
    worktree="$workspace"
  fi
  if [[ -n "$worktree" ]]; then
    legacy_scope="$(basename "$worktree")"
  elif [[ -n "$workspace" ]]; then
    legacy_scope="$(basename "$workspace")"
  fi
  [[ "$legacy_scope" == "$issue"-* ]] || legacy_scope=""
  [[ -n "$scratch_dir" ]] || scratch_dir="$HOME/agent-tmp/$issue"

  log "$issue: $evidence"

  if [[ -n "$worktree" ]]; then
    if [[ -e "$worktree" ]]; then
      repo="$(find_repo_for_worktree "$worktree" "$workspace" || true)"
      worktree_branch="$(git -C "$worktree" symbolic-ref --short HEAD 2>/dev/null || true)"
      if [[ -z "$repo" ]]; then
        log "  SKIP: cannot find owning repo for worktree $worktree"
        return 1
      fi
      if [[ "$DRY_RUN" -eq 1 ]]; then
        log "  would remove worktree: $worktree (repo $repo)"
      else
        ensure_scratch_ignored "$repo"
        if ! run_quiet git -C "$repo" worktree remove "$worktree"; then
          log "  SKIP: worktree remove failed (dirty or locked): $worktree"
          return 1
        fi
        log "  removed worktree: $worktree"
      fi
    else
      repo="$(find_repo_for_worktree "$worktree" "$workspace" || true)"
      [[ -n "$repo" ]] && worktree_branch="$(worktree_branch_for_path "$repo" "$worktree")"
      log "  worktree already absent: $worktree"
    fi
  fi

  if [[ -z "$repo" && -n "$workspace" && -d "$workspace" ]]; then
    if git -C "$workspace" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      repo="$workspace"
    fi
  fi

  local b repo_candidate
  local -a repo_candidates=()
  local -A seen_branches=()
  for b in "$worktree_branch" "$branch"; do
    [[ -n "$b" ]] || continue
    is_base_branch "$b" && continue
    if [[ -z "$repo" ]]; then
      log "  SKIP branch $b: owning repo unknown"
      failed=1
      continue
    fi
    [[ -z "${seen_branches[$repo:$b]:-}" ]] || continue
    seen_branches[$repo:$b]=1
    git -C "$repo" show-ref --verify --quiet "refs/heads/$b" || continue
    if [[ "$DRY_RUN" -eq 1 ]]; then
      log "  would delete branch: $b"
    else
      if run_quiet git -C "$repo" branch -d "$b"; then
        log "  deleted branch: $b"
      else
        log "  left branch (not fully merged): $b"
        failed=1
      fi
    fi
  done

  mapfile -t repo_candidates < <(known_repos)
  for repo_candidate in "${repo_candidates[@]}" "$repo"; do
    [[ -n "$repo_candidate" && -d "$repo_candidate/.git" ]] || continue
    git -C "$repo_candidate" rev-parse --is-inside-work-tree >/dev/null 2>&1 || continue
    while IFS= read -r b; do
      [[ -n "$b" && -z "${seen_branches[$repo_candidate:$b]:-}" ]] || continue
      seen_branches[$repo_candidate:$b]=1
      is_base_branch "$b" && continue
      if [[ "$DRY_RUN" -eq 1 ]]; then
        log "  would delete branch: $b (repo $repo_candidate)"
      else
        if run_quiet git -C "$repo_candidate" branch -d "$b"; then
          log "  deleted branch: $b"
        else
          log "  left branch (not fully merged): $b"
          failed=1
        fi
      fi
    done < <(git -C "$repo_candidate" for-each-ref --format='%(refname:short)' \
      refs/heads 2>/dev/null | grep -iF "$issue")
  done

  remove_scratch "$issue" "$worktree" "$scratch_dir" "$legacy_scope" || failed=1

  if [[ "$failed" -ne 0 ]]; then
    log "  keeping run state for retry/manual cleanup: $issue"
    return 1
  fi

  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "  would clear run state: $issue"
  else
    if "$ROOT/scripts/run_state.sh" clear "$issue" >>"$LOG_FILE" 2>&1; then
      log "  cleared run state: $issue"
    else
      log "  FAILED to clear run state: $issue"
      return 1
    fi
  fi
  return 0
}

reconcile() {
  local state issue url forge branch workspace evidence cleaned=0 kept=0
  shopt -s nullglob
  for state in "$ROOT"/runs/*/state.yaml; do
    issue="$(basename "$(dirname "$state")")"
    url="$(state_get "$state" cr_or_pr_url)"
    forge="$(state_get "$state" forge)"
    branch="$(state_get "$state" branch)"
    workspace="$(state_get "$state" workspace)"
    if evidence="$(merge_evidence "$issue" "$url" "$forge" "$branch" "$workspace")"; then
      if cleanup_issue "$issue" "$state" "$evidence"; then
        cleaned=$((cleaned + 1))
      else
        kept=$((kept + 1))
      fi
    else
      log "$issue: keep (no merged CR/PR evidence)"
      kept=$((kept + 1))
    fi
  done
  shopt -u nullglob
  log "Reconcile summary: cleaned=$cleaned kept=$kept"
}

pressure_detected() {
  local p used avail_kb found=1
  for p in $CHECK_PATHS; do
    [[ -e "$p" ]] || continue
    read -r used avail_kb < <(df -Pk "$p" 2>/dev/null | awk 'NR==2 {
      gsub(/%/, "", $5); print $5, $4
    }')
    [[ -n "${used:-}" && -n "${avail_kb:-}" ]] || continue
    log "Storage $p: ${used}% used, $((avail_kb / 1024 / 1024))GiB free"
    if [[ "$used" -ge "$MAX_USED_PCT" ]] || \
       [[ "$avail_kb" -lt $((MIN_FREE_GB * 1024 * 1024)) ]]; then
      found=0
    fi
  done
  return "$found"
}

report_pressure() {
  local report
  report="$( {
    echo "Storage pressure remains after safe cleanup at $(date -u +%FT%TZ)"
    echo "Thresholds: used >= ${MAX_USED_PCT}% or free < ${MIN_FREE_GB}GiB"
    echo "Checked: $CHECK_PATHS"
    echo "Top $HOME consumers:"
    timeout 120 du -x -d1 "$HOME" 2>/dev/null | sort -nr | head -n 15
  } 2>/dev/null )"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "DRY RUN: would write $ALERT_FILE"
  else
    printf '%s\n' "$report" >"$ALERT_FILE" 2>/dev/null || true
    log "Storage pressure remains; alert written to $ALERT_FILE"
  fi
  while IFS= read -r line; do
    log "  $line"
  done <<<"$report"
}

should_reconcile() {
  local last now
  [[ -f "$STAMP_FILE" ]] || return 0
  last="$(cat "$STAMP_FILE" 2>/dev/null || echo 0)"
  now="$(date +%s)"
  if [[ "$RECONCILE_HOURS" -eq 24 ]]; then
    [[ "$(date +%F)" != "$(date -r "$STAMP_FILE" +%F 2>/dev/null)" ]]
    return
  fi
  [[ $((now - last)) -ge $((RECONCILE_HOURS * 3600)) ]]
}

mark_reconciled() {
  date +%s >"$STAMP_FILE" 2>/dev/null || true
}

case "$MODE" in
  reconcile)
    log "Starting reconcile (dry_run=$DRY_RUN)"
    reconcile
    [[ "$DRY_RUN" -eq 1 ]] || mark_reconciled
    ;;
  pressure-check)
    if pressure_detected; then
      log "Storage pressure detected; running safe cleanup"
      reconcile
      [[ "$DRY_RUN" -eq 1 ]] || mark_reconciled
      if pressure_detected; then
        report_pressure
        exit 2
      fi
    else
      log "Storage within thresholds; no cleanup needed"
      [[ "$DRY_RUN" -eq 1 ]] || rm -f "$ALERT_FILE" 2>/dev/null || true
    fi
    ;;
  auto)
    if pressure_detected; then
      log "Storage pressure detected; running safe cleanup"
      reconcile
      [[ "$DRY_RUN" -eq 1 ]] || mark_reconciled
      if pressure_detected; then
        report_pressure
        exit 2
      fi
    elif should_reconcile; then
      log "Starting scheduled reconcile (dry_run=$DRY_RUN)"
      reconcile
      [[ "$DRY_RUN" -eq 1 ]] || mark_reconciled
    else
      log "No pressure and reconcile interval not reached"
      [[ "$DRY_RUN" -eq 1 ]] || rm -f "$ALERT_FILE" 2>/dev/null || true
    fi
    ;;
esac

exit 0
