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

- `install/flow-master-smsp_kratos.yaml`
- `build/ntnx-api-flow.yaml`
- `misc/ahv-wb-tool.yaml` (AHV + network-stats use `wb`)
- `runtime/ssh-targets.yaml` (hosts/users only; passwords in secrets)
- `review/comments-catalog.yaml` (append patterns; bump seen_count)
