# Nugerrit CI trigger

On nugerrit, Jenkins CI for a change is started by posting a
**change-level** review comment whose text is exactly:

```text
jenkins-make-it-so
```

## How

`POST /a/changes/<id>/revisions/current/review` with JSON
`{"message": "jenkins-make-it-so"}` using HTTP basic auth from
the Gerrit MCP config. Do not print credentials.

## When

- After `forge-submit` push (same turn if the user asked to raise
  the CR)
- At the start of `check-ci` if CI was not yet triggered for the
  current patch set
- After uploading a new patch set that needs a fresh CI run

## Caveats

- Wrong/extra wording will not start the job.
- GitHub PRs use a different trigger; do not post this there.
