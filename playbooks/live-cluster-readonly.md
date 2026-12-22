# Live cluster read-only debug

## Goal

When the Jira has a **cluster with a live repro**, get explicit
access from the user, enter the cluster in **read-only** mode, and
collect logs/status needed to debug — before mutating anything.

## When to use

- Jira (or user) provides a live cluster / PC / VIP with the issue
  already reproducible
- During `root-cause` and/or the RCA-guided `reproduce` phase

## Hard rules

1. **Ask the user for access** first: host/VIP, user, how to SSH
   (or jump host), and confirmation that read-only inspection is OK.
   Do not reuse unrelated lab creds without confirmation.
2. Stay **read-only** until the user explicitly allows mutations
   (install, restart, entity create/delete, config write).
3. Never paste tokens, passwords, or customer data into Jira/CR/
   learnings. Redact evidence under `<scratch_dir>/cluster/`.
4. Prefer commands that only read: logs, `kubectl get/describe`,
   status CLIs, config dumps that do not change state.

## Access

1. Ask for: cluster identity, SSH target(s), runtime
   (CMSP/SMSP/IZ0/IZ), which services matter.
2. **K8s-related issues:** ask for the **bastion VM**. That host
   usually has the kubeconfig. SSH user is typically `root` or
   `nutanix`, with the **same password** for both (confirm with
   user; store only in gitignored secrets if reused).
3. Load secrets only from gitignored files **after** user confirms
   which entry to use, or accept one-time credentials for this run
   (do not commit them). **Never pick a PC/cluster target from secrets alone** — confirm the Jira/user-provided host first, then match it to a secrets entry; ask if they differ.
4. Confirm connectivity (e.g. `ssh … 'hostname; uptime'`).
   - If SSH fails with **host-key change** (`REMOTE HOST IDENTIFICATION HAS CHANGED`): **stop and ask** — show the error and fingerprint mismatch, ask whether to `ssh-keygen -R <host>` and retry, or abort. Do not silently pass `-o StrictHostKeyChecking=no`.
5. On bastion: locate kubeconfig (often under the login user's home
   or a standard path the user points to), then use `kubectl` with
   that config. Do not assume kubeconfig is on the PC itself.
   If unavailable, recover it from **IDF `flow_kube_cluster_config.kubeconfig`**
   (base64/encrypted; decode on the PC via `~/decode_kubeconfig_from_idf.py`)
   — see `learnings/runtime/k8s-kubeconfig-idf.*`.

## Read-only collection (adapt to component)

Capture what the bug needs; skip irrelevant items. Typical set:

- Service / pod health (Flow, Atlas, Adonis, kratos, etc.)
- Recent errors in relevant logs (tail/grep; no huge raw dumps)
- Entity/config status related to the symptom (policies, AGs, NSP,
  networking objects) via read APIs or CLIs
- Version / build strings of implicated services
- For K8s runtimes (via bastion kubeconfig): `get`/`describe`/
  `logs`/`get events`; avoid `apply`/`delete`/`edit`
- For PC CMSP: process/log paths from learnings or user guidance

Save summaries + redacted snippets under `<scratch_dir>/cluster/`.

## After collection

1. Summarize findings for the user (what looks healthy vs broken).
2. Fold into the RCA / reproduce decision briefing.
3. Only then propose next steps (deeper RCA, targeted repro, mutating
   debug, or code fix options).

## Learnings

If useful read-only commands or log paths are confirmed, write
non-secret notes under `learnings/runtime/` and
`scripts/commit_learning.sh`.
