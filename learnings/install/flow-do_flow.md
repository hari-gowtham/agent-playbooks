# Flow/Atlas PC patch: direct files first, `do_flow` fallback

For PC CMSP Flow/Atlas changes, prefer replacing the changed runtime
files directly. This avoids a dev-machine build plus install when the
PC can run the updated source files as-is.

1. Confirm the runtime and exact repo-file → PC-target-file mappings.
   Ask if either is unknown.
2. On the PC, create `~/backup/<ISSUE>/<timestamp>/`, copy every
   original target file there (preserve paths/metadata), and verify
   the backup before replacing anything.
3. Copy the changed files to their target paths, preserving
   ownership/permissions. Reload/restart the affected service using
   the confirmed runtime procedure.
4. Fall back to the tracked build/install script when the change
   needs compilation, code generation, dependency/package updates,
   direct replacement fails, or the running service does not pick up
   the replaced files:

   ```bash
   FLOW_WORKSPACE=~/main \
   FLOW_PC_SSH_TARGET=nutanix@<PC_IP> \
     ~/agent-playbooks/scripts/do_flow.sh
   ```

   `FLOW_WORKSPACE` defaults to the current Flow tree, then `~/main`.
   PC target resolution order is `FLOW_PC_SSH_TARGET`, `FLOW_PC_IP`
   (user defaults to `nutanix`), then `pc.ssh_target` from the
   gitignored `config/user.local.yaml`. There is no shared default PC
   IP. `SSHPASS` is optional and uses `sshpass -e`; otherwise normal
   SSH authentication is used.

   Optional shell alias:

   ```bash
   alias do_flow="$HOME/agent-playbooks/scripts/do_flow.sh"
   ```

   Other playbook users can call the script path directly, with or
   without the alias.

Do not use package-manager install commands for this path. For SMSP
Salus/Atlas/Hermes, use
`learnings/install/smsp-salus-atlas-hermes.*` instead. For other
SMSP/IZ0/IZ variants not covered by a learning, discover the correct
install with the user, then write a new learning under
`learnings/install/`.
