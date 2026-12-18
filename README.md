# Agent Playbooks

Harness-agnostic playbooks for Nutanix Flow/Atlas/Adonis bug work.

Works with Cursor, OpenCode, and Claude CLI. The playbooks and YAML
here are the source of truth; harness adapters are thin pointers.

## Setup on a developer machine

### 1. Prerequisites

- Git, curl, and Python 3
- Python 3.11 or newer for the Gerrit and Nutanix v4 MCP servers
- Docker with a running daemon for the Atlassian MCP server
- Network/VPN access to the Jira, Confluence, Sourcegraph, Gerrit, and
  PC endpoints you intend to use
- The standard Nutanix `main` checkout at `~/main`. Setup verifies this
  checkout and does not clone it. `flow-master`, `networking-master`,
  and `ntnxdb-master` are branches of this one repo.

### 2. Clone the playbooks

```bash
git clone <agent-playbooks-repo-url> ~/agent-playbooks
cd ~/agent-playbooks
```

### 3. Run setup

```bash
./setup.sh
```

Setup auto-detects OpenCode, Cursor, or Claude. To choose explicitly:

```bash
./setup.sh --harness opencode   # or: cursor, claude
```

The default MCP selection is `all`. Use `--mcps` to select a subset:

```bash
./setup.sh --mcps atlassian,gerrit,sourcegraph,nutanix-v4
./setup.sh --mcps none
```

Useful options:

- `--non-interactive`: use existing values and `AGENT_SETUP_*`
  environment variables; required values must already be available.
- `--dry-run`: show planned actions without changing files.
- `--skip-install`: write configuration without installing dependencies.
- `--skip-verify`: skip local and network verification.
- `--home DIR`: override the resolved login home.

Setup prompts for service URLs, tokens, and PC credentials as needed.
Existing values are reused, so rerunning setup is safe. Credentials are
written only to mode-`600` gitignored files, not to tracked playbooks.

### 4. Repository discovery

Setup reads the repository names in `config/project-map.yaml`, finds
local Git checkouts, and writes `config/project-map.local.yaml`
(gitignored). Playbooks use this file to resolve each repo's actual
location on this machine.

By default setup searches `$HOME` plus existing `/workspace`,
`/workspaces`, `/src`, `/repos`, `/opt`, and `/data` roots. To replace
those roots, use a colon-separated list:

```bash
AGENT_SETUP_REPO_SCAN_ROOTS="$HOME/work:/mnt/src" ./setup.sh
```

Re-run setup after cloning or moving a checkout. Existing valid custom
paths in `project-map.local.yaml` are preserved. Setup does not clone
component source repositories; it only manages the MCP server
checkouts.

### 5. Load the playbooks in the harness

- **OpenCode**: point it at `~/agent-playbooks` and load `AGENTS.md`.
- **Claude CLI**: load `CLAUDE.md`, which points to `AGENTS.md`.
- **Cursor**: use `adapters/cursor/SKILL.md` as the skill and
  `adapters/cursor/agent.md` as the agent definition; both load
  `AGENTS.md`.

Restart or reload the harness after setup so it picks up the MCP
configuration.

### 6. Start work

Open the harness in `~/agent-playbooks` and trigger with a Jira id:

```text
Work on ENG-1234
```

Follow `playbooks/orchestrate-bug.md`: one phase at a time, with
**yes/proceed** between phases. Ask immediately when blocked.

## Layout

- `setup.sh` — installs/configures MCPs, discovers local repos, and
  writes machine-local configuration
- `config/` — project map, machine-local repo map, and user templates
- `playbooks/` — phase playbooks + orchestrators
- `learnings/` — durable knowledge (auto-commit; secrets gitignored)
- `runs/<ISSUE>/` — parallel per-issue state
- `scripts/` — deterministic helpers, including the portable
  `do_flow.sh` Flow/Atlas build/install fallback. It uses the current
  Flow tree or `~/main`, and resolves the PC from
  `FLOW_PC_SSH_TARGET`, `FLOW_PC_IP`, or `pc.ssh_target` in the
  gitignored `config/user.local.yaml`; the `do_flow` alias is optional.
- `seeds/` — imported skill content, including `cleanup-local`
- `adapters/` — Cursor / OpenCode / Claude wrappers
- Bug scratch lives in `<worktree>/.agent-tmp/<ISSUE>/` so cleanup
  removes it with the worktree; `~/agent-tmp/<ISSUE>/` is only the
  no-worktree fallback

## Interaction rules

- Phase gate: status update + yes/proceed
- Clarify immediately; do not guess
- MCP if available, else CLI; nudge to install missing CLIs
- No tokens or customer data in Jira/CR/PR/learnings
- PC creds only in `learnings/runtime/secrets.local.yaml` (gitignored)
- Use the `cleanup-local` skill to reconcile bugs closed/merged
  outside the agent; terminal close also runs the same local cleanup.
  `scripts/install_cleanup_cron.sh` installs a nightly safe reconciler
  with storage-pressure thresholds
