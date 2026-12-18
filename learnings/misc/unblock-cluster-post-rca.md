# Unblock cluster after RCA

Leftover cluster state (stale CRs, stuck ACLs) can block FT even
after RCA is clear. Phase `unblock-cluster.md` runs after RCA (and
after reproduce on the code-fix path):

1. Read-only check for leftovers.
2. Tell the user what is wrong and the **exact** cleanup plan.
3. Wait for approve / modify / skip.
4. Mutate only if they approve (or per their modified plan).

Never clean the setup silently.
