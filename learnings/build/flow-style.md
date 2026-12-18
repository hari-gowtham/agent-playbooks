# Flow-style build and unit tests

For `~/main` branches (`flow-master`, `networking-master`,
`ntnxdb-master`) and other xgear-based trees:

- **Build:** only `xgear make -j12` (optional target allowed).
  Never plain `make` / `make -j12`.
- **Unit tests:** only
  `xgear make test ARGS="-V -R <testcase>"`.
  Never `pytest` / `python -m pytest` directly.

**Gate:** unit tests must **succeed** before leaving `implement-ut`
or advancing to self-code-review / patch. If tests fail, fix and
re-run; do not proceed on red tests unless the user explicitly
overrides after seeing the failure.
