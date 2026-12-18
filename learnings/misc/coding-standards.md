# Coding standards (from Cursor rules)

Ported so OpenCode/Claude match Cursor behavior.

1. **Line length ≤ 80** — break at commas/operators; use parentheses
   for Python continuations.
2. **No trailing whitespace** — lines must not end with spaces/tabs;
   blank lines must be empty.
3. **Python logs/exceptions** — always f-strings, e.g.
   `logger.info(f"Processing {count} items")`,
   `raise ValueError(f"Invalid value: {value}")`.

Self-code-review must flag violations of these rules.
