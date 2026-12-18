# K8s kubeconfig fallback via IDF

When the **bastion has no kubeconfig** (or the user can't locate it) for a
K8s issue, Flow already persisted it in IDF.

- **IDF entity:** `flow_kube_cluster_config` — column `kubeconfig`.
- **Encodings:** plain `base64` (container mode, `flow_enable_service_as_container`) or `util.security.symmetric_cipher.encrypt_text` (production PC, SMSP key). Decode tries cipher first, then `base64.b64decode` with padding fix.

## How to recover

Run the helper **on the PC itself** (where `insights_interface` + SMSP key live), not just the bastion:

```bash
scp ~/decode_kubeconfig_from_idf.py nutanix@<PC_IP>:/tmp/
ssh nutanix@<PC_IP> "/usr/local/nutanix/bin/python3 /tmp/decode_kubeconfig_from_idf.py --out-dir /tmp/flow_kubeconfigs"
# single cluster:
# ... --cluster-uuid <uuid>
# stdout only:
# ... --stdout
# if flow-service is a container:
# docker exec flow-service python3 /tmp/decode_kubeconfig_from_idf.py --out-dir /tmp/flow_kubeconfigs
```

Output on the PC: `/tmp/flow_kubeconfigs/kubeconfig-<name>-<uuid>.yaml`
(0600, pretty-printed YAML). Copy it to the bastion and to
`<scratch_dir>/flow_kubeconfigs/` on the local machine, then
`KUBECONFIG=<path> kubectl get nodes` to verify.

**Note:** Decrypt of production-mode rows only works on the PC (or inside `flow-service` container with the key mount).

Script source: `~/decode_kubeconfig_from_idf.py` (413 lines, handles both encodings; see its docstring).

See also `learnings/runtime/k8s-bastion.*` (primary path) and `playbooks/live-cluster-readonly.md`.
