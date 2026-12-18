# Live cluster read-only debug

If the bug has a live repro cluster:

1. Get access details and explicit OK from the user.
2. For **K8s**: use the **bastion VM** (kubeconfig there; SSH
   `root` or `nutanix`, usually same password) — see
   `k8s-bastion.*`.
3. SSH/enter in **read-only** mode.
4. Read logs and status needed for the symptom.
5. Do not install, restart, or mutate entities until the user
   allows it.

See `playbooks/live-cluster-readonly.md`.
