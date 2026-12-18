# Adonis patch on PC

Imported from patch-adonis skill (commands only). Passwords live in
`learnings/runtime/secrets.local.yaml`.

Prefer direct replacement of runtime files when they can be used
without a build, after backing up originals under
`~/backup/<ISSUE>/<timestamp>/` on the PC. Fall back to this build and
install path for compiled/generated artifacts or when direct
replacement fails.

See `seeds/patch-adonis/SKILL.md` for full step sequence:
build ntnx-api-flow, build ntnx-api-prism-service with SNAPSHOT
microseg version, SCP artifacts, restart adonis.
