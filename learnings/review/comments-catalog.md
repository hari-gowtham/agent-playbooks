# Review comments catalog

Human-readable twin of `comments-catalog.yaml`.

Each successful review (of others), address-comments (on our CR/PR),
or self-code-review that finds a recurring lesson should append:

- **Theme** — naming, tests, error handling, etc.
- **Lesson** — what to look for next time
- **Sanitized example** — no secrets / customer data
- **Good fix** — preferred remediation pattern

Before drafting new review comments or doing a self-review, read
this file and the YAML catalog and reuse prior lessons.

## Patterns

### rollback-respect-mode-skip-apply (error_handling)

- **Lesson**: Rollback restore must not translate+apply CRs for modes
  that intentionally skip App/Iso apply (e.g. Save). Delete leftovers
  only when the failed update may have applied App/Iso
  (Save->Apply/Monitor); stay-in-Save should skip restore without
  delete.
- **Example**: Why do we need this delete if creation of CRs during
  rollback is skipped in case of Save mode?
- **Good fix**: If old mode is Save: never restore. Delete App/Iso
  only when new mode is Apply/Monitor; stay-in-Save returns without
  delete. Keep defense-in-depth skip in restore helper.
- **Seen**: ENG-1020711 (reviewer, self_review)

### delete-cleanup-gates-vs-leftovers (error_handling)

- **Lesson**: Delete-path mode gates that skip CNI cleanup can leave
  orphan CRs after failed Apply transitions; allow cleanup for modes
  that create AGs or can retain leftover App/Iso CRs.
- **Example**: Save-mode delete skipped `_delete_flow_cni_entities` so
  stale CNS App/Iso CRs survived PC policy delete.
- **Good fix**: Always call Flow CNI entity delete when k8s flag is on
  (including Save); keep Atlas gated on Apply/Monitor only; include
  Save in App/Iso and AG CR delete mode allow-lists.
- **Seen**: ENG-1020711 (self_review)

### style-80-fstring-logs (style)

- **Lesson**: New Python logs/exceptions should use f-strings; keep
  lines ≤80 and no trailing whitespace.
- **Example**: Prefer f-string log lines under 80 columns with no
  trailing WS.
- **Good fix**: Split long f-string logs across lines; verify git diff
  for trailing whitespace before LGTM.
- **Seen**: ENG-1020711 (self_review)

### crcl-full-chain-from-origin (correctness)

- **Lesson**: For entities created on a remote cluster and synced
  through PC, a flat RCL plus a one-hop CRCL is insufficient. Configure
  CRCL entries for the entire path from the originating cluster, since
  PC only forwards when a CRCL entry prefix matches its chain and the
  remaining chain is longer than the schema RCL size.
- **Example**: A one-entry CRCL is skipped at PC when the synced
  entity's chain already has size 1; downstream IZ never receives the
  entity.
- **Good fix**: Start CRCL at the origin (for example SMSP ->
  Multicluster) and add the next hop (Multicluster ->
  InfrastructureZone). Validate against
  `MarkInterfacesToForwardEntityTo` before push.
- **Seen**: ENG-995044 (addressing_own)

### dependent-proto-contract (design)

- **Lesson**: When IDF `nested_field_index`/`nested_field_type` maps to
  a protobuf owned by another unmerged change, link it with `Depends-On`
  and list the field-index mapping. Reviewers cannot verify indexes or
  wire types without the defining proto.
- **Example**: `flow.FlowNatsConfig` is not defined in this workspace;
  add the dependent change URL so index/type mapping can be verified.
- **Good fix**: Add the `Depends-On` URL in the commit message, confirm
  `int64`/`kInt64` against the proto, and enumerate indexes that are
  deliberately skipped.
- **Seen**: ENG-995044 (addressing_own)

### fqdn-pii-consistency (security)

- **Lesson**: Hostname/FQDN attributes should follow the file's existing
  `pii_type` conventions rather than only marking UUID attributes.
- **Example**: `infrastructure_zone_uuid` is `kRemoveMetric` while
  `nats_fqdn` is not; most `fqdn` attributes use `kRemoveMetric`.
- **Good fix**: Add `pii_type: kRemoveMetric` to `nats_fqdn` (and similar
  hostname attributes) while editing the entity.
- **Seen**: ENG-995044 (addressing_own)

### multihop-live-sync-evidence (tests)

- **Lesson**: Template tests validate proto shape, not multi-hop
  replication. Reviewers need evidence that a row written on the origin
  appears on the destination through PC.
- **Example**: Add or point to an IDF-IDF sync test/manual verification
  showing the SMSP-created entity arrives on IZ; list it under
  `Tests run`.
- **Good fix**: Run `insights_entity_proto_templates_test` for schema
  coverage, then add an IDF-IDF sync/manual check for SMSP -> PC -> IZ. If
  live evidence is unavailable, state that explicitly rather than
  implying full coverage.
- **Seen**: ENG-995044 (addressing_own)

### idf-eviction-expiration-tombstones (correctness)

- **Lesson**: IDF memory eviction, backend expiration, and tombstone
  purging are separate mechanisms. `is_evictable` controls cache residency
  and is fixed after initial entity-type registration;
  `expiration_timestamp_usecs` controls backend auto-delete;
  `deleted_entity_retention_in_secs` only controls when tombstones become
  eligible for the separately scheduled purge.
- **Example**: Setting `deleted_entity_retention_in_secs: 30` does not
  purge tombstones every 30 seconds. The default purge process runs weekly.
- **Good fix**: Set `is_evictable: true` before first registration when a
  backlog must not pin memory. Set the absolute expiration on every
  create/update (omitting it on update clears the old expiration), and
  size the tombstone backlog independently from live-entity retention.
- **Seen**: ENG-995044 (reviewing_others)

### idf-evictable-query-index-design (performance)

- **Lesson**: Index for the intended support queries, not only the current
  replay path and not every stored payload field. Evictable entity queries
  cannot raw-sort on a non-indexed column with a raw limit, non-indexed
  filters may require raw-data fetches, and results exceeding
  `max_filtered_evictable_entities` fail (default 1000).
- **Example**: A backlog entity type has many display-only fields and a
  handful of common filters; indexing every attribute increases write and
  memory cost without making the support queries safer.
- **Good fix**: Keep an explicit index matrix: timestamp/sort keys and
  common selective lookup fields indexed; display counters and low-value
  post-filter fields raw-only. Exercise `List(limit)`, intended filters,
  and replay against an evictable type before approving.
- **Seen**: ENG-995044 (reviewing_others)

### deployment-role-owns-data-plane-config (correctness)

- **Lesson**: A routing-only control plane such as Flow Central must not
  populate host/NATS data owned by another component. Gate per-IZ config
  publication on the role that owns it rather than on a broad deployment
  mode.
- **Example**: On Flow Central we should not populate NATS information
  for hosts; that is IDO's responsibility.
- **Good fix**: Return early from visualization reconciliation on Flow
  Central. Gate per-IZ `flow_nats_config` publication on `is_flow_iz0()`
  backed by a dedicated gflag, while SMSP keeps visualization without
  publishing per-IZ config.
- **Seen**: ENG-995050 (addressing_own)

### idf-unevictable-index-justification (performance)

- **Lesson**: Small unevictable config entities already stay resident, so
  indexes add write and memory cost without making full-type reads more
  reliable. Require a concrete query path and measured latency need.
- **Example**: Why do we need indexes on an unevictable entity type when
  no elevated latencies have been observed?
- **Good fix**: Remove `is_index_column`/`index_type` from every attribute;
  retain the nested-field mappings and PII settings. Verify current
  consumers use full-type watch/read paths before removing them.
- **Seen**: ENG-995044 (addressing_own)
