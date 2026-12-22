# Phase: map-repo-runtime

## Goal

Map the bug to component, repo/branch, forge, workspace, and runtime.

## Inputs

- Triage summary
- `config/project-map.yaml`
- `config/project-map.local.yaml` (machine-local repo paths, when present)
- Optional prior `learnings/runtime/` and `learnings/misc/`

## Steps

1. Score `symptom_heuristics` keywords against Jira text.
2. Use **code-flow understanding** (search/call graph) to confirm or
   overturn the keyword guess. Do not rely on keywords alone.
3. Resolve from project-map:
   - local path / branch (Flow/Atlas/IDF → `main` checkout + branch)
   - `main` is one repo: `flow-master` / `networking-master` /
     `ntnxdb-master` are branches, not separate repos.
   - For `primary_repo`, follow-on `via_repo` / `updates`, and other
     referenced repos, first use `repositories.<repo>.path` from
     `config/project-map.local.yaml` when present. Otherwise expand
     the component's `local_path` from `config/project-map.yaml`
     (normally `~/main` or `~/<repo>`). Search local branches/clones
     before Sourcegraph (`playbooks/code-search.md`).
   - forge (nugerrit vs github)
   - follow-on repos (Adonis proto parent; AHV after stats)
   - for `ahv` / `ahv-nutanix-network-stats`: require `wb`
     (`learnings/misc/ahv-wb-tool.*`)
4. Runtime (Flow/Atlas):
    - Check starter `runtime_inference_rules` in `config/project-map.yaml` + `learnings/runtime/runtime-inference.*` first; if they match, propose but still confirm with user.
    - If no rule fits or Jira/context is still ambiguous → **ask** which runtime (cmsp_pc / smsp_kratos / iz0_flow_central / iz_flow, etc.).
    - After user answers, offer to save a non-secret learning for next time (append to both config and `learnings/runtime/runtime-inference.*`; auto-commit after success).
5. FCS: CNI type from Jira; if absent, **ask**.
6. Default: one primary repo. If implementation may span repos,
   propose the list and confirm.
7. Confirm the resolved workspace exists. If it is missing, re-run
   `setup.sh` to refresh `config/project-map.local.yaml`, then ask where
   the clone lives if discovery still cannot find it.
8. Try isolated worktree — **canonical owner for worktree creation** is this phase (via `create-worktree.md`). Later phases (e.g. `implement-ut`) only retry if `worktree_path` is still empty. Prefer isolated worktree, do not dirty primary checkout:
   - For `ahv` / `ahv-nutanix-network-stats`: use `wb` workflow
     (`learnings/misc/ahv-wb-tool.*`): `wb create work/<ISSUE>` and
     record `wb_work_name`, `worktree_path`, and `scratch_dir`.
   - For `main` (flow-master / networking-master / ntnxdb-master) and
     other plain-git repos: **try** `git worktree` if available:
     ```bash
     git -C <primary_path> worktree list  # verify worktree support
     git -C <primary_path> fetch origin <base_branch>
     git -C <primary_path> worktree add -b <ISSUE>-<slug> ~/tmp/<ISSUE> origin/<base_branch>
     ```
     On success: set `workspace` and `worktree_path` to
     `~/tmp/<ISSUE>` (the worktree), keep primary checkout on its
     base branch, and initialize `scratch_dir` at
     `~/tmp/<ISSUE>/.agent-tmp/<ISSUE>` with `.agent-tmp/` added to
     the repo's local git exclude (see `create-worktree.md`). On
     failure (worktree unsupported, path occupied, branch exists):
     **ask** user, fall back to primary path with
     `worktree_path=""`, use `~/agent-tmp/<ISSUE>` as `scratch_dir`,
     and note the reason in `state.yaml:notes`.
   - For single-repo github (adonis, fcs, etc.): same `git worktree`
     try with `origin/<default_branch>` as base.
9. Update run state (`component`, `repo`, `branch`, `forge`,
   `runtime`, `workspace`, `worktree_path`, `scratch_dir`,
   `wb_work_name`).

## Outputs

- Mapping table (component, path, branch, forge, runtime, follow-ons)
- Request **yes/proceed** to root-cause

## Done when

User confirms the mapping (or corrected mapping).
