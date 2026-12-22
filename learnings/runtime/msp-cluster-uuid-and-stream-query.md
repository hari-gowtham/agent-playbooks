# MSP cluster UUID and IDF StreamQuery requirements

On an IZ, read `/etc/mspdeployedparams/config/cluster-uuid` when
`infrastructure_zone_uuid` is empty. This MSP-mounted value is the IZ
identity used by Flow and is authoritative; the IZ-local IDF `cluster` entity
can represent the Prism/PE cluster and leave `infrastructure_zone_uuid` empty.
Keep the cluster-entity read only as a fallback for environments without the
MSP mount.

`cpdb.StreamQuery` sorts by `_entity_id_`, and live IDF rejects the query
unless `_entity_id_` is also in the selected raw columns. Include it in every
raw StreamQuery selection list, and assert the selected columns in tests.

Verified during PR-123 patch deployment with no explicit
`infrastructure_zone_uuid`: FNIS resolved the mounted cluster UUID, became
Ready, and connected to its IZ NATS forwarding consumer.