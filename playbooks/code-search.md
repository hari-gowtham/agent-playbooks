# Code search: local first, Sourcegraph fallback

## Why

Local checkouts are the freshest source of truth and include uncommitted
work. Use Sourcegraph only when local search has no useful hit or the
code is not available locally.

## Repo layout (read before searching)

`config/project-map.yaml` is authoritative.

- Many components share the **single `main` repository**, normally
  cloned at `~/main`. `flow-master` (Flow), `networking-master` (Atlas),
  and `ntnxdb-master` (IDF) are **branches of `main`**, not separate
  repos. Do not search only the currently checked-out branch; search the
  branch mapped to the component.
- Other components are standalone clones at their mapped `local_path`
  (for example `~/ntnx-api-flow`, `~/flow-container-security`,
  `~/ahv-nutanix-network-stats`,
  `~/flow-network-ingestion-service`). Use those paths; do not assume
  they live under `~/main`.
- Follow-on repos and their local paths are also in the project map.

## Search order

1. Resolve component → `primary_repo`, `branch`, `local_path`, and run
   workspace/worktree from `config/project-map.yaml` and
   `runs/<ISSUE>/state.yaml`.
2. Search the mapped local checkout first:
   - Worktree or standalone clone: `rg -n "<symbol-or-error>" <path>`.
   - `~/main` branch, even when another branch is checked out:
     ```bash
     git -C ~/main grep -n "<symbol-or-error>" <branch> -- '<pathspec>'
     git -C ~/main log <branch> -- <path>
     git -C ~/main show <branch>:<path>
     ```
     Use `origin/<branch>` if the local branch is absent. Prefer the
     issue worktree when it exists.
   - Check local history/prior fixes with `git log`, `git blame`, and
     `git log -S"<symbol>"`.
3. If the answer is not in that checkout, search the other relevant
   local branches/clones from the project map (including follow-on
   repos) before using the network.
4. Only when local search has no useful hit, or the code is not cloned
   locally, use Sourcegraph MCP (`keyword_search`, `nls_search`,
   `read_file`, `find_references`, `commit_search`, `diff_search`).
   - Scope to the mapped repo. For `main` components the repo is `main`;
     the branch is a revision/filter, not a repo name.
   - If Sourcegraph finds a repo with no mapped `local_path`, ask the
     user where it is cloned (or whether to clone it) before assuming.
5. For shared APIs/callers: check local references first, then
   Sourcegraph `find_references` if local coverage is incomplete.

## Notes

- A miss in the current checkout is not a miss everywhere: search the
  component's mapped branch and other mapped clones before Sourcegraph.
- Sourcegraph may lag local branches; prefer local for in-progress work.