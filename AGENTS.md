# Agent entry (Cursor / OpenCode / generic)

You are running the portable bug-work system in
`~/agent-playbooks`.

## On every bug task

1. Read `config/project-map.yaml`, `config/project-map.local.yaml` (when
   present), and `config/user.local.yaml` (when present). For each repo,
   use `repositories.<repo>.path` from the machine-local map when set;
   otherwise use the mapped `local_path`. For PC work, prefer a
   Jira/user-provided target for the task, then fall back to
   `pc.ssh_target` from the user config. If neither exists, ask the
   user. Never assume a default PC IP.
2. Read `learnings/misc/coding-standards.*`,
   `learnings/build/flow-style.*`,
   `learnings/install/flow-do_flow.*` when relevant.
   For SMSP Salus/Atlas/Hermes patching, also read
   `learnings/install/smsp-salus-atlas-hermes.*`.
   For `ahv` / `ahv-nutanix-network-stats`, also read
   `learnings/misc/ahv-wb-tool.*` and use `wb`.
3. Run `playbooks/ensure-mcp.md` / `scripts/check_mcp.sh`; if MCP
   missing, nudge and offer install via `seeds/mcp-*-setup/`.
4. Read `playbooks/orchestrate-bug.md` and follow it.
5. Create or load `runs/<ISSUE-KEY>/state.yaml` via
   `scripts/run_state.sh init <ISSUE>` and validate it (`scripts/run_state.sh validate <ISSUE>`; repair with `repair` on drift); try isolated `git worktree` at
   `~/tmp/<ISSUE>` when available (see `playbooks/create-worktree.md`
   and `playbooks/map-repo-runtime.md:8`) — fall back to primary
   checkout only if worktree unsupported, with a note. Worktree creation is owned by `map-repo-runtime`/`create-worktree`; later phases only retry if `worktree_path` is still empty.
6. After each phase: summarize and **wait for yes/proceed** — ask explicitly and block until user answers. Use your harness's question tool when available (OpenCode: `question`, Claude: `AskQuestion`, Cursor: chat ask) — otherwise wait for free-text `yes`/`proceed` in chat. Never invent a tool name. No silent auto-continue.
7. If anything is unclear: **ask immediately** (same harness question/chat mechanism).
8. At work planning, repro planning, implementation, and review
   comment addressal: follow `playbooks/decision-briefing.md`
   (gist of what exists, how we would change it, options). Use
   Confluence/Jira/code for context; ask the user if missing.
9. Before install/patch/unknown build: read `learnings/` via `learnings/INDEX.md` and the matching `applies_when` entry (check `learnings/install/*`, `learnings/runtime/*`, `learnings/build/*`); if no entry fits, discover with user then write a new YAML+md with `applies_when`.
10. After successful new discovery: write learning YAML+md and run
    `scripts/commit_learning.sh` (never commit secrets).
11. Temporary files, helper scripts, and downloads live in the
    bug's worktree at `.agent-tmp/<ISSUE>/` (the run's `scratch_dir`)
    and stay there until cleanup. This includes repro logs, JSON
    payloads, kubeconfigs, archives, helper scripts, and `mktemp`
    output. Set `TMPDIR=<scratch_dir>` for commands that would
    otherwise write to `/tmp`. Never use `/tmp`, `~/Downloads`,
    `$HOME`, or the repo root for bug scratch. If no worktree exists,
    fall back to `~/agent-tmp/<ISSUE>/` and record it in
    `scratch_dir`. If `scratch_dir` is empty or missing, create it
    under the worktree and add `.agent-tmp/` to the repo local
    `info/exclude` before writing any temp file (see
    `playbooks/create-worktree.md`).

## Implement gate

Local unit tests must **pass** before leaving `implement-ut`
(Flow-style: `xgear make test ARGS="-V -R …"`). Fail → fix →
re-run until green (`fix-iterate.md`). Same failure stuck → ask
user. New failure after a fix → inform user and continue. Do not
advance on red tests without an explicit user override after
seeing failures.

## Setup / not-a-bug

If no code change is needed: tell the user, use
`playbooks/closeout-no-code.md`, mark Jira Done as agreed, skip
implement/patch/verify/forge, and run full local cleanup
(`cleanup-local.md`). Always clean worktrees and issue-scoped local
artifacts when a task is done (merged or no-code close).

## Local cleanup / reconciliation

Use the `cleanup-local` skill (`seeds/cleanup-local/SKILL.md`,
`playbooks/cleanup-local.md`) to clean per-bug run state, worktrees,
branches, scratch, and build artifacts. Users may merge/close bugs
directly without the agent: on demand, scan every `runs/*/state.yaml`,
verify Gerrit/GitHub merge evidence, and clean only confirmed-done
work. Terminal bug close and no-code close must run this same
cleanup, not just worktree removal.

For unattended reconciliation, install the cron runner with
`scripts/install_cleanup_cron.sh`. It runs
`scripts/cleanup_local_cron.sh --auto` once nightly (2:17 AM by
default), scans local runs daily,
and also runs the same safe cleanup when a checked filesystem crosses
its storage-pressure limits (defaults: >90% used or <20 GiB free).
Cron mode never prompts and never cleans anything without Gerrit/GitHub
**merged** evidence; it logs decisions instead. Overrides live in
gitignored `config/cleanup.local.env` (template:
`config/cleanup.env.example`).

## Cluster fix loop

After patch: verify; if it fails, investigate, fix, re-apply,
verify again until it works. Same stuck symptom → ask user. New
symptom after a fix → inform user and continue.

## PC deployment

For PC changes, prefer direct replacement of changed runtime files
when safe, **after** confirming the PC target (Jira/user → `pc.ssh_target` in `config/user.local.yaml` → ask; never from secrets alone) and **after** creating a timestamped backup under `~/backup/<ISSUE>/<timestamp>/` on the PC. Verify the backup before replacing. If SSH reports a host-key change, stop and ask (do not silently bypass). Fall back to build + install only when direct replacement is not applicable or fails. Follow `playbooks/patch-deploy.md`.

## Review tasks

Use `playbooks/orchestrate-review.md` when reviewing others.
For comments on your CR/PR, use `playbooks/address-comments.md`;
standalone runs bootstrap and map repo/runtime first.
Always read and update `learnings/review/comments-catalog.*`.

## After implement

Run `playbooks/self-code-review.md` (prefer the **self-code-review**
agent) before patch-deploy. Feed new lessons into the review catalog.

## Code search

Local first, Sourcegraph fallback: follow
`playbooks/code-search.md`. Most components are branches of the single
`main` repo (`flow-master`, `networking-master`, `ntnxdb-master`), not
separate repos. Other repos and their default paths are in
`config/project-map.yaml`; machine-specific paths are in
`config/project-map.local.yaml`. Search the mapped local
branches/clones before Sourcegraph.

## Tools / MCP

Prefer MCP when present for Jira/Gerrit/etc.; otherwise CLI/REST in
each playbook. Code search is the exception: local first (see above).
Credentials: **only** in gitignored
`learnings/runtime/mcp.secrets.local.yaml` and
`learnings/runtime/secrets.local.yaml` (non-transferable).
Template: `config/mcp.json.template`.
If a CLI or MCP is missing, nudge install and offer to run setup.

## Repro entities

For creating entities: read microseg v4.4 API reference
https://developers.internal.nutanix.com/api-reference?namespace=microseg&version=v4.4
and use `seeds/uranus-api-files/` / `learnings/misc/entity-apis.*`.

## Live repro cluster

If the bug has a live cluster: get access from the user, enter
**read-only**, and inspect logs/status needed to debug
(`playbooks/live-cluster-readonly.md`). No installs/restarts/
mutating APIs until the user allows them.

For **K8s** issues: bastion VM has kubeconfig; SSH as `root` or
`nutanix` (usually same password). See
`learnings/runtime/k8s-bastion.*`.
