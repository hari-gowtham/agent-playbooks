# Runtime inference (starter)

Mirrors `config/project-map.yaml: runtime_inference_rules` in human-readable form. The starter is intentionally small; the agent must **ask** when the Jira/context is still ambiguous.

| When the Jira says | Likely runtime | Learning |
|---|---|---|
| K8s, bastion, mspctl, ntnx-flow namespace, salus/atlas/hermes on SMSP | smsp_kratos | `learnings/install/smsp-salus-atlas-hermes.*` |
| PC IP/VM, Flow service on PC, do_flow, direct file replace on CMSP | cmsp_pc | `learnings/install/flow-do_flow.*` |
| IZ0 (Flow Central) or IZ Flow with NATS/flow_nats_config + IDF/K8s | iz0_flow_central | `learnings/runtime/k8s-bastion.*` |
| Flow Container Security / CNI type | flow_container_security / cmsp_pc | `learnings/runtime/k8s-bastion.*` |

**Write policy:** after each successful run that resolves an ambiguous runtime, append a new non-secret heuristic to both this file and `config/project-map.yaml`. Never add a shared PC IP — PC target comes from the Jira/user target or `pc.ssh_target` in `config/user.local.yaml`.
