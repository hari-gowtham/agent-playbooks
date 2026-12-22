# OpenCode adapter

Point OpenCode at `~/agent-playbooks`.

1. Load `~/agent-playbooks/AGENTS.md`.
2. Use orchestrators under `~/agent-playbooks/playbooks/`.
3. Prefer any configured MCP tools; otherwise CLI fallbacks in each
   playbook.
4. After each phase: ask explicitly and wait for user yes/proceed before continuing — use the harness's question tool when available (OpenCode: `question`, Claude: `AskQuestion`, Cursor: chat ask), otherwise wait for free-text yes/proceed in chat. Never invent a tool name. No silent auto-continue. Same for any decision briefing or `ask immediately` moment.
5. For stale local work / bugs closed outside the agent: use the
   `cleanup-local` skill (`~/agent-playbooks/seeds/cleanup-local/SKILL.md`).
