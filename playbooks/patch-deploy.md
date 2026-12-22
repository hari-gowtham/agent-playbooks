# Phase: patch-deploy

## Goal

Patch the target PC/runtime, then support verify iteration until the
fix works on cluster. Prefer direct replacement of changed runtime
files over a dev-machine build + install when the runtime can use the
files directly.

## Inputs

- Mapped repo + runtime
- `learnings/install/<repo>-<runtime>.{yaml,md}` if present
- `learnings/install/flow-do_flow.*` for PC Flow/Atlas
- `learnings/install/smsp-salus-atlas-hermes.{yaml,md}` for SMSP
  Salus/Atlas/Hermes
- Seeds: `seeds/patch-adonis/` for Adonis
- `playbooks/fix-iterate.md`

## Steps

1. Read matching install learning:
   - PC Flow/Atlas: `learnings/install/flow-do_flow.*`
   - SMSP Salus/Atlas/Hermes:
     `learnings/install/smsp-salus-atlas-hermes.*`
2. Choose the deployment path:
   - **Direct file replacement (preferred when safe):** the PC runs
     source/script files directly, exact target paths are known, and
     the change needs no compilation, code generation, dependency
     update, or package/install metadata change.
   - **Build/install (fallback):** direct replacement is unsupported
     or unsafe, the change produces compiled/generated artifacts, or
     direct replacement failed or did not fix the behavior. If target
     paths/restart steps are unknown, ask before choosing this path.
3. If no learning covers the runtime:
   - Adonis: start from `seeds/patch-adonis/SKILL.md` (ask PC IP;
     keep passwords in secrets.local.yaml only)
   - PC Flow/Atlas: discover direct target paths/restart steps with
     the user; use `scripts/do_flow.sh` when a build/install is
     required
   - SMSP/IZ variants not covered by a learning: discover the K8s
     patch/install with the user; do not assume the PC `do_flow`
     script applies
4. Confirm target host before any remote copy, install, or restart:
    - Resolve PC target in priority order: **Jira/user-provided target → user confirmation → `pc.ssh_target` from `config/user.local.yaml` → ask**. Never pick from secrets alone without confirming this is the intended target for *this* task.
    - Echo the resolved `ssh_target` (host + user) and wait for explicit user yes/proceed before the first SSH/SCP/install/restart. This prevents patching the wrong PC when multiple PCs are in history.
    - If SSH reports a **host-key change** (`REMOTE HOST IDENTIFICATION HAS CHANGED`, `Host key verification failed`, or `known_hosts` mismatch): **stop, do not use `-o StrictHostKeyChecking=no` to bypass silently**. Show the error, the expected vs actual host fingerprint/line, and ask the user whether to clear the old key (`ssh-keygen -R <host>`) and retry, or abort. Record the decision. See `scripts/{scp_pc.sh,restart_pc.sh}` which already disable host-key checking — surface the underlying mismatch instead of ignoring it.
5. For **direct file replacement**:
   - Resolve every repo-file → PC-target-file mapping; do not guess.
   - Before replacing anything, create
     `~/backup/<ISSUE>/<timestamp>/` on the PC. Copy each original
     target file there, preserving its path and metadata, and record
     the original path. Use one timestamped backup dir per attempt.
   - Confirm the backup exists and is readable **before** replacing.
   - Copy the changed files to the PC and replace the targets. Keep
     existing ownership/permissions; reload/restart only as required
     by the runtime learning.
   - If replacement or startup fails, restore the originals from
     this backup before trying another approach.
6. For **build/install**, use the matching learning. Preserve a
   pre-install backup under `~/backup/<ISSUE>/<timestamp>/` as well
   when existing files will be overwritten.
7. Hand off to `verify-fix`. If verify fails, return here after
   code/config fixes and **re-apply** until verify succeeds
   (`fix-iterate.md`). Tell the user when the same failure
   repeats or a new failure appears.
8. On success with a new workflow: write learning pair +
   `scripts/commit_learning.sh`.
9. Never commit secrets; never paste passwords into learnings md.

## Outputs

- What was deployed where (each attempt if iterating)
- Deployment method (direct replacement, build/install, or SMSP
  binary/wheel/image patch)
- PC backup path and original-file manifest for rollback; for SMSP,
  the recorded original image/deployment state
- Request **yes/proceed** to verify-fix (or back after a fix)

## Done when

Deploy finished for the current attempt, or user postpones deploy.
