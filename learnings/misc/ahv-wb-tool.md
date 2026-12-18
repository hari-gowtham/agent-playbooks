# AHV `wb` tool (ahv + network-stats)

For **`ahv`** and **`ahv-nutanix-network-stats`**, use the **`wb`**
tool. Do not raise CRs with a plain `git push` to
`refs/for/...` for these trees when `wb` is available.

`ahv-nutanix-network-stats` is the AHV submodule at
`rpmsrc/nutanix-network-stats`. Prefer working from `~/ahv` so
`wb cr` files both the submodule CR and the ahv pointer CR.

## Install (once)

```bash
git clone https://nugerrit.ntnxdpro.com/a/ahv-tools ahv-tools-wb
cd ahv-tools-wb
unset PYTHONUSERBASE
make -C wb develop
```

Binary: `~/.local/bin/wb`. Docs: https://wb.ahv.nutanix.com/

## Typical network-stats change

```bash
cd ~/ahv
git submodule update --init --recursive
wb setup
wb create work/<JIRA-KEY>
wb submodule -a nutanix-network-stats
# edit under rpmsrc/nutanix-network-stats, commit there
cd ~/ahv
wb commit
wb cr
```

Amend: amend in the submodule, then `wb commit --amend` and
`wb cr` from `~/ahv`.

Jira API token warning from `wb setup` is optional and does not
block the workflow.

## Cleanup when done

When the Jira task is done (merged or no-code close), remove the
`wb` work entry / git worktree for that issue. Record
`wb_work_name`, `worktree_path`, and `scratch_dir` in run state when
creating, and follow `playbooks/cleanup-local.md` on closeout (it uses
`playbooks/cleanup-worktree.md`). Prefer the `wb` documented
remove/delete for `work/<JIRA-KEY>`; confirm with
`git worktree list` afterward.
