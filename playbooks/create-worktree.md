# Create isolated worktree (try when available)

## Goal

Keep primary checkouts (`~/main`, etc.) clean. Prefer an isolated
`git worktree` per Jira issue when the repo/tooling supports it.

## When

- After `map-repo-runtime.md` has chosen `component`/`repo`/`branch`.
- Again at start of `implement-ut.md` if `worktree_path` is still empty
  and the fix has not yet touched the tree.

## Try worktree, fall back with note

1. Read `runs/<ISSUE>/state.yaml` (`workspace`, `worktree_path`,
   `scratch_dir`, `wb_work_name`).
2. If `worktree_path` already set and `git worktree list` shows it:
   reuse it, but ensure its `.agent-tmp/<ISSUE>` scratch dir and the
   repo local `.agent-tmp/` exclude exist (step 5) before writing
   temp files.
3. Determine primary path + base branch. Resolve each repo through
   `config/project-map.local.yaml` (`repositories.<repo>.path`) first,
   then fall back to `config/project-map.yaml` (`local_path`).
   - `main` (flow-master / networking-master / ntnxdb-master): primary
     from the local map's `main` path (default `~/main`), base
     `origin/<branch>` from `project-map.yaml`.
   - `ahv*`: **do not use git worktree** — use `wb` workflow
     (`learnings/misc/ahv-wb-tool.md`): `wb create work/<ISSUE>`.
   - Other plain-git repos (adonis, fcs, etc.): primary from the local
     map or mapped `local_path`, base `origin/<default_branch>`.
4. **Try** worktree creation (all via `bash`, best-effort):
   ```bash
   git -C <primary_path> rev-parse --is-inside-work-tree
   git -C <primary_path> worktree list
   git -C <primary_path> fetch origin <base_branch>
   # branch name: <ISSUE>-<short-slug> (e.g. ENG-1020674-cadmus-fix)
   git -C <primary_path> worktree add -b <new_branch> ~/tmp/<ISSUE> origin/<base_branch>
   git -C <primary_path> worktree list  # confirm
   ```
5. On **success**:
   - Create the bug scratch dir inside the worktree:
     `~/tmp/<ISSUE>/.agent-tmp/<ISSUE>`.
   - Add `.agent-tmp/` to the repo's local git exclude so temporary
     files do not make the worktree dirty. Cleanup removes the
     scratch with the worktree.
   - Record `workspace`, `worktree_path`, and `scratch_dir`:
   ```bash
   mkdir -p ~/tmp/<ISSUE>/.agent-tmp/<ISSUE>
   git_dir="$(git -C <primary_path> rev-parse --git-common-dir)"
   case "$git_dir" in /*) ;; *) git_dir="<primary_path>/$git_dir" ;; esac
   grep -qxF '.agent-tmp/' "$git_dir/info/exclude" || \
     printf '%s\n' '.agent-tmp/' >> "$git_dir/info/exclude"
   scripts/run_state.sh set <ISSUE> \
     workspace=~/tmp/<ISSUE> \
     worktree_path=~/tmp/<ISSUE> \
     scratch_dir=~/tmp/<ISSUE>/.agent-tmp/<ISSUE>
   ```
   All later edits/builds/tests run under `~/tmp/<ISSUE>`. All
   temporary files, helper scripts, and downloads go under
   `scratch_dir`, never in the source tree or `/tmp`.
6. On **failure** (unsupported, path occupied, branch exists, permission):
   - Do **not** block the bug flow.
   - Ask the user: proceed in primary checkout or clean up and retry?
   - Fall back: keep `workspace` as primary path, leave
     `worktree_path=""`, use `~/agent-tmp/<ISSUE>` as `scratch_dir`,
     and append reason to `notes`:
     ```bash
     mkdir -p ~/agent-tmp/<ISSUE>
     scripts/run_state.sh set <ISSUE> \
       scratch_dir=~/agent-tmp/<ISSUE> \
       notes="worktree unavailable: <reason>; using primary"
     ```
7. Record outcome in run notes; subsequent phases use whatever
   `workspace`/`worktree_path`/`scratch_dir` were set. For `wb` work
   branches, use `<worktree_path>/.agent-tmp/<ISSUE>` as
   `scratch_dir`; when `wb` works directly in `~/ahv`, use
   `~/ahv/.agent-tmp/<ISSUE>` and add `.agent-tmp/` to
   `~/ahv/.git/info/exclude`.

## Cleanup

On terminal done (merged / no-code close) run
`playbooks/cleanup-local.md` (which uses
`playbooks/cleanup-worktree.md`) and clear run state.

## Notes

- Worktree support is ubiquitous in modern git; this “try” is
  defensive for odd mirrors or `wb`-managed trees.
- Never force-remove a dirty worktree without user ack.
