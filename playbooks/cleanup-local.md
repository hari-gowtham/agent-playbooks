# Cleanup local per-bug artifacts (reconcile + terminal)

## Goal

Remove the local state created to work on a bug:
`runs/<ISSUE>/state.yaml`, git / `wb` worktrees, per-issue local
branches, the worktree's `.agent-tmp/<ISSUE>/` scratch, the
no-worktree fallback `~/agent-tmp/<ISSUE>*`, and `~/tmp/<ISSUE>*`
scratch/build output/logs/archives.

Use this playbook in two ways:

- **Reconcile all** (on demand): bugs may have been merged/closed
  directly by the user without the agent running its terminal phase.
  Check every local run and clean the ones that are actually done.
- **Terminal cleanup**: called from `orchestrate-bug.md`,
  `closeout-no-code.md`, and `update-jira.md` when a bug closes.

## Hard rules

- Never clean from Jira status alone. For code work require Gerrit /
  GitHub **merged** evidence, or an explicit user ack that unmerged
  work is abandoned/no-code.
- Interactive runs: show the exact issue → evidence →
  paths/branches list and get **yes/proceed** before deleting. No
  silent cleanup. The unattended cron runner is the only exception:
  it logs the evidence and paths instead of prompting, and it is
  pre-authorized only for changes proven merged.
- Never force-remove a dirty worktree or delete an unmerged branch
  without explicit ack. Prefer `git worktree remove` and
  `git branch -d`.
- Touch only issue-scoped paths. Shared checkouts, unrelated `~/tmp`
  content, build caches, and other issues' files stay.
- If merge state cannot be determined, leave everything and report.

## 1. Discover local work

Read every run state (including `status: done` runs that were never
cleared):

```bash
cd ~/agent-playbooks
for f in runs/*/state.yaml; do
  [ -e "$f" ] || continue
  echo "===== $f"
  cat "$f"
done
```

Collect per issue: `status`, `outcome`, `branch`, `workspace`,
`worktree_path`, `scratch_dir`, `wb_work_name`, `cr_or_pr_url`,
`notes`.

List worktrees for every mapped repo that exists. Resolve paths from
`config/project-map.local.yaml` first, then `config/project-map.yaml`,
plus any repo referenced by a run state:

```bash
git -C <main_path> worktree list --porcelain
git -C <ahv_path> worktree list --porcelain 2>/dev/null || true
# repeat for each existing mapped repo / run-state repo
```

For each issue also look for issue-scoped dirs/files, including
worktrees whose directory name differs from the Jira key but is
recorded in state (for example `<user>-flow-nats-iz-manager`):

```bash
ls -ld ~/tmp/<ISSUE> ~/tmp/<ISSUE>-* \
  ~/agent-tmp/<ISSUE> ~/agent-tmp/<ISSUE>-* 2>/dev/null || true
```

Also note worktrees/dirs whose names contain the issue key even when
no run state exists; treat those as candidates only after user
confirmation. Prefix matches are not proof of ownership: if a path is
a worktree or run dir for another issue/CR, keep it out of this
issue's cleanup.

## 2. Determine whether each bug is done

For every issue with local artifacts:

1. **Saved CR/PR URL** (`cr_or_pr_url`):
   - Gerrit/nugerrit: use MCP `gerrit_get_change_details` (preferred)
     or the Gerrit REST API. A URL may include a patch-set suffix
     (`/12345/6`); use the change number. Done means status `MERGED`.
   - GitHub: `gh pr view <url> --json state,mergedAt,url,headRefName,baseRefName`.
     Done means `state` is `MERGED` / `mergedAt` is non-null.
2. **No saved URL, but code may have been pushed**:
   - Gerrit: query `message:<ISSUE> status:merged` (add
     `branch:<state branch>` when useful). Match the repo/branch and
     issue key before trusting the result.
   - GitHub: resolve `<owner/repo>` from the mapped local `origin`
     or project map, then use `gh search prs "<ISSUE>" --repo
     <owner/repo> --merged` and/or `gh pr list --repo <owner/repo>
     --head <branch> --state all --json number,state,mergedAt,url,title,headRefName`.
     Confirm the PR belongs to this issue.
3. **No CR/PR** (possible no-code/setup close): check Jira via MCP
   when available and apply the table below. Jira Done alone never
   proves code merged.

| Evidence | Action |
| --- | --- |
| Gerrit/GitHub change is `MERGED` | Eligible for cleanup |
| Jira Done/Closed and run is no-code, or user confirms no code is needed | Eligible after user confirms cleanup |
| CR/PR still open/new, or Jira not done | Keep; report |
| CR/PR abandoned/closed without merge, or Jira closed but change unmerged | Keep unless user explicitly says discard |
| No access / ambiguous result | Keep; report |

## 3. Build the cleanup plan

For each eligible issue, map exactly what will be removed:

- `worktree_path` / `workspace` from state, plus matching entries from
  `git worktree list`
- `wb_work_name` (AHV) or `work/<ISSUE>` under `~/ahv`
- The per-issue local branch from `state.branch` plus the branch
  shown for each removed worktree by `git worktree list` (never a
  base branch such as `flow-master`, `networking-master`,
  `ntnxdb-master`, or `main`)
- The worktree's `.agent-tmp/<ISSUE>/` scratch (including repro
  logs, helper scripts, downloads, JSON/kubeconfigs, and
  `TMPDIR` output), which is removed with the worktree. Ensure
  `.agent-tmp/` is in the repo's local `info/exclude` so it does not
  block removal.
- The no-worktree fallback `~/agent-tmp/<ISSUE>*` and any
  `~/tmp/<ISSUE>*` paths, including logs/JSON/archives and build
  output. Include only paths mapped to this issue; list other prefix
  matches separately and leave them alone unless the user assigns them
  here
- `runs/<ISSUE>/`

Present a table: issue, merged/closed evidence, worktrees, branch,
scratch/build paths, run state. Ask **yes/proceed** once for the
approved batch.

## 4. Execute the approved cleanup

For each approved issue:

1. **AHV `wb` work**: read `learnings/misc/ahv-wb-tool.*`; prefer the
   documented `wb` remove/delete for `work/<ISSUE>`. If unavailable,
   fall back to `git -C ~/ahv worktree remove <path>` after confirming
   the path.
2. **Plain git worktree** (the `.agent-tmp/` scratch is ignored and
   disappears with the worktree):
   ```bash
   git_dir="$(git -C <primary_repo> rev-parse --git-common-dir)"
   case "$git_dir" in /*) ;; *) git_dir="<primary_repo>/$git_dir" ;; esac
   grep -qxF '.agent-tmp/' "$git_dir/info/exclude" || \
     printf '%s\n' '.agent-tmp/' >> "$git_dir/info/exclude"
   git -C <primary_repo> worktree remove <worktree_path>
   ```
   Stop and ask if it is dirty or removal fails. Do not use `--force`
   without explicit ack.
3. **Local branch** (only per-issue branches from state and from the
   removed worktree's `git worktree list` entry, after the worktree
   is gone):
   ```bash
   git -C <primary_repo> branch -d <branch>
   ```
   If git refuses because the branch is not fully merged, ask before
   using `-D`.
4. **Scratch/build paths**: remove only the exact approved paths
   (`rm -rf -- <path>`), not unexpanded globs.
5. **Run state**:
   ```bash
   scripts/run_state.sh clear <ISSUE>
   ```

## 5. Verify and report

- Re-run `git worktree list` for each touched repo.
- Confirm each approved path and `runs/<ISSUE>` no longer exists.
- Report: cleaned issues with evidence, and retained issues with the
  reason (open CR, unmerged, unknown status, dirty worktree, user
  skipped).

## 6. Unattended cron / storage-pressure mode

`scripts/cleanup_local_cron.sh` is the non-interactive runner for the
steps above. It exists so a developer machine can reconcile bugs that
were merged/closed outside the agent and react when local storage is
under pressure. Interactive and cron modes use the same safety rules:

- Only changes proven `MERGED` on Gerrit/GitHub are eligible.
- No Jira-only, abandoned, no-code, open, ambiguous, or unknown changes
  are auto-cleaned.
- Worktree removal and branch deletion are never forced. A dirty or
  locked worktree stops that issue's cleanup.
- Logs show the evidence and every path/branch acted on; no prompt is
  issued from cron.

Install the nightly entry (2:17 AM by default; it preserves existing
crontab entries):

```bash
cd ~/agent-playbooks
scripts/install_cleanup_cron.sh
```

Default behavior:

- `--auto` runs once nightly; it checks storage and reconciles all
  runs at most once per `AGENT_CLEANUP_RECONCILE_INTERVAL_HOURS` (24,
  meaning once per calendar day).
- Storage pressure means any `AGENT_CLEANUP_CHECK_PATHS` filesystem
  is above `AGENT_CLEANUP_MAX_USED_PCT` (90) **or** has less than
  `AGENT_CLEANUP_MIN_FREE_GB` (20) free. Defaults check `$HOME`.
- On pressure, it runs the same safe reconcile immediately. If
  pressure remains, it writes
  `~/.local/state/agent-playbooks/storage-pressure.alert` with the
  top local consumers and the latest cleanup log. It does not delete
  unmerged work or shared caches just to make the alert go away.

Overrides: copy `config/cleanup.env.example` to
`config/cleanup.local.env` (gitignored). For example:

```bash
AGENT_CLEANUP_MAX_USED_PCT=85
AGENT_CLEANUP_MIN_FREE_GB=30
AGENT_CLEANUP_CHECK_PATHS="/home /mnt/build"
AGENT_CLEANUP_RECONCILE_INTERVAL_HOURS=12
```

Useful commands:

```bash
scripts/cleanup_local_cron.sh --reconcile --dry-run
scripts/cleanup_local_cron.sh --reconcile
scripts/cleanup_local_cron.sh --pressure-check --dry-run
scripts/cleanup_local_cron.sh --auto
scripts/install_cleanup_cron.sh --schedule '17 * * * *' --dry-run
scripts/install_cleanup_cron.sh --uninstall
```

Cron state lives in `~/.local/state/agent-playbooks/`:
`cleanup-cron.log`, `cleanup-cron.out`, `cleanup-cron.lock`,
`last-reconcile.epoch`, and `storage-pressure.alert`.

## Relationship to other cleanup docs

`cleanup-worktree.md` remains the low-level worktree/`wb` removal
reference. This playbook is the full cleanup used by the
`cleanup-local` skill and by terminal bug closeout; it covers run
state, branches, scratch, and build artifacts as well.
