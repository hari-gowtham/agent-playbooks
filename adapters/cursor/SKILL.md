---
name: agent-playbooks
description: >-
  Portable bug-to-closure and review playbooks. Use when the user
  provides a Jira id, asks to work a bug, patch/deploy, raise CR/PR,
  address review comments, or review Gerrit/GitHub changes.
---

# Cursor adapter

Read and follow `~/agent-playbooks/AGENTS.md`.

For bugs: `~/agent-playbooks/playbooks/orchestrate-bug.md`.
For comments on your CR/PR:
`~/agent-playbooks/playbooks/address-comments.md` (bootstrap and map
repo/runtime first when run standalone).
For reviewing others: `~/agent-playbooks/playbooks/orchestrate-review.md`.
For local cleanup / bugs closed outside the agent:
`~/agent-playbooks/playbooks/cleanup-local.md` (the `cleanup-local`
skill under `seeds/cleanup-local/`).
