# Learnings

Durable knowledge written after successful runs.

## Layout

| Path | Purpose |
|------|---------|
| `install/` | Install/patch runbooks per repo+runtime |
| `runtime/` | Environment quirks, SSH targets (non-secret) |
| `runtime/secrets.local.yaml` | PC credentials — **gitignored, never commit** |
| `runtime/mcp.secrets.local.yaml` | MCP tokens/passwords — **gitignored, never commit** |
| `runtime/live-cluster-readonly.*` | Live cluster read-only debug norms |
| `runtime/k8s-bastion.*` | Bastion VM + kubeconfig for K8s issues |
| `review/` | Review norms + `comments-catalog` (growing comment lessons) |
| `build/` | Build/test commands discovered from repos |
| `misc/` | Other confirmed facts |

## Format

Each learning should have a pair when possible:

- `*.yaml` — machine steps (commands, paths, preconditions)
- `*.md` — short human context (why, caveats)

## Write policy

1. Before install/patch/unknown build: **read** matching learnings.
2. If missing: discover with the user during the run.
3. After **success**: auto-write YAML+md, then auto-commit
   **non-secret** files only.
4. Never `git add` anything matching secret patterns in `.gitignore`.
5. On later failure: correct learning after successful retry, then
   auto-commit again.

## Naming

Examples:

- `install/flow-do_flow.yaml` (PC CMSP Flow/Atlas direct-replace + do_flow fallback)
- `install/smsp-salus-atlas-hermes.yaml` (SMSP K8s patch runbook)
- `install/adonis-pc.yaml` (Adonis build + deploy)
- `build/flow-style.yaml` (Flow-style `xgear make` / `xgear make test`)
- `misc/ahv-wb-tool.yaml` (AHV + network-stats use `wb`)
- `runtime/k8s-bastion.yaml` (bastion + kubeconfig for K8s runtimes)
- `runtime/ssh-targets.yaml` (hosts/users only; passwords in secrets)
- `review/comments-catalog.yaml` (append patterns; bump seen_count)

## Lookup (before install/patch/unknown build)

1. Check this README table and the index in `learnings/INDEX.md` (or `learnings/*/INDEX.md` when present).
2. Then read the matching file: `install/<repo>-<runtime>`, `runtime/<topic>`, `build/<repo>`.
3. Every learning MUST declare `applies_when` (or `name` + `applies_when`) so the agent can test whether it fits the task. If no entry covers your runtime/repo, discover with the user, then **write a new learning** with that `applies_when` before closing.

## Runtime inference

`config/project-map.yaml: runtime_inference_rules` starts with a minimal starter set (see `learnings/runtime/runtime-inference.*` for the human-readable version). It is NOT empty by design — the starter guides the agent to ask only when the Jira/context is still ambiguous. After each successful run that resolves an ambiguous runtime, append a new non-secret heuristic to both that config and its learning file.
