# Flow PC memory profiling

A master PC (`<pc-ip>`, build
`f682e87ab4b0751d2366aa23b3eb138d8ea7ac7f`) reproduced post-warm-up
Flow RSS growth using read-only `top.INFO` data: approximately
`10.6-11.2 MiB/day`, comparable to the `7.6.0.6` investigation.
This reproduction did not prove the allocation source.

A test-only `tracemalloc` agent was then installed with explicit user
approval. The agent was started from a background thread after
`gevent_monkey_patch()`. Its baseline preceded most Flow imports, so
the first interval mostly captured startup allocations. Within about
five minutes, traced bytes reached `164548168` and process RSS reached
`1143280 KiB`; the uninstrumented process was about `250 MiB` RSS.
The live PC cgroup limit was `1.5 GiB`.

The test was aborted, the original launcher checksum was restored, and
`cluster start` recovered Flow with no cgroup OOM. Temporary files were
archived under `~/agent-tmp/ENG-997913/master-pc-instrumentation/` and
removed from the PC.

Do not repeat full-startup tracing on a live Flow process or use the
startup import/`unique_id_allocator.py` tracebacks to explain the slow
leak. Prefer read-only sysstats/cgroup evidence on live systems. If
allocation tracing is needed, use an isolated repro, start after warm-up,
and bound the tracing window and memory headroom.

On the tested PC, SIGTERM to Flow did not auto-restart it; the service
monitor exited after child status `0`. Restore the intended launcher
first, then use `/home/nutanix/cluster/bin/cluster start` and verify the
replacement PID.

A second run used a 900-second warm-up delay, 300-second snapshots, and a
six-hour automatic tracing stop with a temporary 4 GiB cgroup. It collected
72 snapshots without OOM. The dominant linear product growth was a ZK
watch-callback leak: Flow's missing
`/appliance/logical/flow/is_flex_mode_enabled` node is polled every five
seconds with `watch_cb`, and each callback remains in
`RawZookeeperSession.__cb_table`. The four associated tracebacks grew
`2351164` bytes, fitted at `8.93 MiB/day`. Isolated watched calls grew the
callback table one entry per call; no-watch controls stayed flat.

This is not master-only. The same manager and missing-node path exist in
`flow-microseg-7.6.0` and `flow-microseg-7.6.0.6`. More importantly, the
original runtime logged `FlowModeSwitchManager initialized with
is_flex_mode=False`, proving the manager was active. An earlier claim that
the code was absent from 7.6 incorrectly compared the AOS runtime commit
`158a717` instead of the Flow source branches. The remaining original-runtime
gap is trigger state: the INFO line does not distinguish an absent node
(leaky polling) from an existing `b"False"` node (normal watch).

The node writer is Atlas's Flow Controller/SMSP path, not the Flow reader.
On `networking-ganges-7.6.0.6-pc`, SMSP create and upgrade call
`_set_flow_smsp_features_enablement_state_in_zk()`, which writes both `"True"`
and the default `"False"`. The SMSP update task writes only when
`is_flex_mode_enabled` is present and changed. `set_zk_node_value()` updates an
existing node or creates its parents and the node on first write. Therefore
App mode alone does not explain an absent node after a successful current
create/upgrade.

A normal non-containerized CMSP Flow master falls through
`master.py:70-84,118-119` and initializes `FlowModeSwitchManager`; only the
already-SMSP-enabled/in-progress CMSP case returns early. No non-SMSP writer
was found. This explains the missing node on the reproduced classic PC and
provides a plausible missing-node route for the original runtime, but does
not prove its historical state. No standalone node-deletion path was found in the checked
7.6.0.6 networking source.

The instrumented process RSS rose from `253092` to `304712 KiB` while traced
live Python objects reached only `4980704` bytes. Do not use the instrumented
RSS slope as a native leak rate; use it to identify traced Python owners and
keep native/tracer overhead separate.

The run was rolled back to the original launcher checksum and 1.5 GiB cgroup.
`cluster start` produced healthy Python Flow PID `1842816` at `250320 KiB`
VmRSS with `oom_kill=0`. Evidence is under
`~/agent-tmp/ENG-997913/master-pc-instrumentation/remote-evidence-run-002/`;
remote scratch was removed.