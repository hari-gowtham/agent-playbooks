# K8s access via bastion

For Kubernetes-related issues (SMSP/IZ0/IZ Flow/Atlas, FCS, etc.):

1. Ask the user for the **bastion VM** address.
2. SSH as `root` or `nutanix` — password is usually the **same**
   for both (confirm; keep in gitignored secrets only).
3. Use the **kubeconfig on the bastion** for `kubectl` (read-only
   until the user allows mutations).
4. Do not assume kubeconfig lives on the Prism Central / lab PC.
5. If kubeconfig is **unavailable on the bastion**, retrieve it from
   **IDF table `flow_kube_cluster_config`** (column `kubeconfig`,
   base64 or SMSP-encrypted) — see `learnings/runtime/k8s-kubeconfig-idf.*`
   and `~/decode_kubeconfig_from_idf.py`.

See also `playbooks/live-cluster-readonly.md`.
