# Learnings index

Read the relevant entry **before** install/patch/unknown build. Every entry declares `applies_when` so you can test fit.

## Install / patch

| File | When |
|------|------|
| `install/flow-do_flow.yaml` + `.md` | Flow/Atlas on PC CMSP — direct file replace first, `do_flow.sh` fallback. `applies_when: component [flow, atlas], runtime [cmsp_pc]` |
| `install/smsp-salus-atlas-hermes.yaml` + `.md` | Flow/Atlas/Hermes on SMSP K8s — sleep-patched Deployment flow. `applies_when: components [salus, flow, atlas, hermes], runtime [smsp, smsp_kratos]` |
| `install/adonis-pc.yaml` + `.md` | Adonis (ntnx-api-flow / prism-service) on PC — Maven build + wheel install. `repos: [ntnx-api-flow, ntnx-api-prism-service]` |

## Runtime / cluster

| File | When |
|------|------|
| `runtime/runtime-inference.yaml` + `.md` | Starter heuristics for `map-repo-runtime` runtime choice; mirrors `config/project-map.yaml: runtime_inference_rules`. |
| `runtime/k8s-bastion.yaml` + `.md` | K8s runtimes (SMSP/IZ0/IZ) via bastion kubeconfig; read-only until ack. `applies_when: k8s_runtime: true`. |
| `runtime/k8s-kubeconfig-idf.yaml` + `.md` | Recover kubeconfig from IDF `flow_kube_cluster_config.kubeconfig` when bastion path unknown. |
| `runtime/live-cluster-readonly.yaml` + `.md` | Live repro cluster — read-only logs/status before mutating. |
| `runtime/flow-pc-memory-profiling.yaml` + `.md` | Flow PC memory-growth tracing (tracemalloc) caveats. `applies_when: component flow, runtime cmsp_pc, task memory_growth`. |
| `runtime/msp-cluster-uuid-and-stream-query.yaml` + `.md` | FNIS on IZ — MSP cluster-uuid fallback + StreamQuery `_entity_id_` requirement. `applies_when: component flow-network-ingestion-service, runtime iz`. |

## Build / style

| File | When |
|------|------|
| `build/flow-style.yaml` + `.md` | `xgear make` / `xgear make test` for `flow-master`, `networking-master`, `ntnxdb-master` style trees. `applies_when: repo_or_branch [flow-master, networking-master, ntnxdb-master]`. |
| `misc/coding-standards.yaml` + `.md` | ≤80 cols, f-string logs, style gates. |
| `misc/nugerrit-ci-trigger.yaml` + `.md` | Trigger nugerrit CI with `jenkins-make-it-so` comment. `forge: nugerrit`. |
| `misc/ahv-wb-tool.yaml` + `.md` | `ahv` / `ahv-nutanix-network-stats` `wb` workflow. |
| `misc/entity-apis.yaml` + `.md` | Entity API reference (microseg v4.4) + Uranus api_files for repro. |
| `misc/unblock-cluster-post-rca.yaml` + `.md` | Post-RCA leftover-CR cleanup plan after approved unblock. |

## Review

| File | When |
|------|------|
| `review/comments-catalog.yaml` + `.md` | Accumulated review-comment patterns from own + others' reviews; read before self-review and review-others. |

If no entry covers your repo/runtime, discover with the user, then **write a new learning** YAML+md with `applies_when` and `scripts/commit_learning.sh`.
