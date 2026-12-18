# SMSP patch runbook: Salus, Atlas, Hermes

Use this for Flow/Atlas changes on SMSP Kubernetes. It complements
`flow-do_flow.*`, which is the PC CMSP direct-file/`do_flow` path.
These patches are temporary: pod recreation restores the image state.

Before mutating SMSP, get the user's explicit approval and confirm the
target. For bastion/kubeconfig access see
`learnings/runtime/k8s-bastion.*`; live clusters are read-only until
mutation is allowed (`playbooks/live-cluster-readonly.md`). Record the
original Deployment image/state for rollback.

## Common setup

Run from SMSP (or wrap the `kubectl` commands with
`mspctl cluster ssh flow --cmd`). On SMSP, `mspctl` is often under
`/home/nutanix/cluster/bin`:

```bash
export PATH=<mspctl-path>:$PATH
mspctl cluster ssh flow
```

Copy files from SMSP to Flow nodes:

```bash
mspctl cluster ssh flow --copy \
  --src <source-path> \
  --dst <destination-path> \
  --all
```

`--all` copies to every Flow node; omit it when the source document
for a component does not require it.

All Deployments and pods below are in namespace `ntnx-flow`.

---

## Patch Salus on SMSP

### 1. Build the binary

On the build machine, in the Salus source directory:

```bash
cd <salus-source-directory>
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
  go build -trimpath -ldflags="-w -s" -o <scratch_dir>/flow-salus .
```

### 2. Copy binary to SMSP nodes

Copy `<scratch_dir>/flow-salus` to SMSP `/tmp/flow-salus` first if
the build ran elsewhere, then from SMSP:

```bash
export PATH=<mspctl-path>:$PATH
mspctl cluster ssh flow --copy \
  --src /tmp/flow-salus \
  --dst /home/nutanix/flow-salus \
  --all
```

### 3. Put Deployment into sleep mode

Connect to a Flow node and patch the Deployment to run
`sleep infinity`:

```bash
mspctl cluster ssh flow

kubectl patch deploy salus -n ntnx-flow --type='json' -p='[
  {"op":"add","path":"/spec/template/spec/containers/0/command","value":["sleep"]},
  {"op":"add","path":"/spec/template/spec/containers/0/args","value":["infinity"]}
]'

kubectl rollout status deploy/salus -n ntnx-flow

POD=$(kubectl get pods -n ntnx-flow \
  -l app.kubernetes.io/name=salus \
  -o jsonpath='{.items[0].metadata.name}')
```

### 4. Replace the binary

```bash
kubectl -n ntnx-flow cp \
  /home/nutanix/flow-salus \
  "$POD:/home/nutanix/bin/flow-salus"

kubectl -n ntnx-flow exec "$POD" -- \
  chmod +x /home/nutanix/bin/flow-salus
```

### 5. Start patched Salus

```bash
kubectl -n ntnx-flow exec "$POD" -- \
  sh -c 'cd /home/nutanix/bin && nohup ./flow-salus >/tmp/salus_start.log 2>&1 &'
```

### 6. Verify the patch

```bash
kubectl -n ntnx-flow exec "$POD" -- ps aux

kubectl -n ntnx-flow exec "$POD" -- \
  ls -l /home/nutanix/bin/flow-salus

kubectl -n ntnx-flow exec "$POD" -- \
  tail -50 /tmp/salus_start.log

kubectl -n ntnx-flow exec -it "$POD" -- \
  tail -f /tmp/salus_start.log
```

### 7. Revert the patch

```bash
kubectl patch deploy salus -n ntnx-flow --type=json -p='[
  {"op":"remove","path":"/spec/template/spec/containers/0/command"},
  {"op":"remove","path":"/spec/template/spec/containers/0/args"}
]'

kubectl rollout status deploy/salus -n ntnx-flow
```

Important:

- Keep `sleep infinity` as PID 1 while using the patched binary.
- Do not delete the pod or restart the Deployment while the patch is
  active.
- The patched binary is not persistent across pod recreation.
- Reverting restores the original container entrypoint and binary from
  the configured image.

---

## Patch Atlas on SMSP

### 1. Put Deployment into sleep mode

```bash
kubectl patch deploy atlas -n ntnx-flow --type='json' -p='[
  {"op":"add","path":"/spec/template/spec/containers/0/command","value":["sleep"]},
  {"op":"add","path":"/spec/template/spec/containers/0/args","value":["infinity"]}
]'

kubectl rollout status deploy/atlas -n ntnx-flow

POD=$(kubectl get pods -n ntnx-flow \
  -l app.kubernetes.io/name=atlas \
  -o jsonpath='{.items[0].metadata.name}')
```

### 2. Copy the patched wheel

```bash
kubectl cp <wheel-path> \
  "$POD:/tmp/<wheel-filename>" -n ntnx-flow
```

### 3. Install the wheel

```bash
kubectl exec -n ntnx-flow "$POD" -- \
  sudo /home/nutanix/.venvs/bin/bin/pip3.9 install --force-reinstall \
  /tmp/<wheel-filename>
```

### 4. Start patched Atlas

```bash
kubectl exec -n ntnx-flow "$POD" -- \
  sudo bash -c 'cd /home/nutanix/bin && nohup ./start_services.sh >/tmp/atlas_start.log 2>&1 &'
```

Keep `sleep infinity` as PID 1.

### 5. Verify the patch

```bash
kubectl exec -n ntnx-flow "$POD" -- \
  ps aux | grep -E 'sleep|atlas|start_services'

kubectl exec -n ntnx-flow "$POD" -- \
  grep -n "FlexSecurityGroupBatchApply" \
  /home/nutanix/.venvs/bin/lib/python3.9/site-packages/atlas/client/method_names.py

kubectl exec -n ntnx-flow "$POD" -- \
  tail -100 /tmp/atlas_start.log

kubectl exec -it -n ntnx-flow "$POD" -- \
  tail -f /tmp/atlas_start.log

kubectl -n ntnx-flow exec deploy/atlas -- \
  grep -E 'FlexSecurityGroupBatchApply|Hermes batch timing|batch timing' \
  /tmp/atlas_start.log
```

### 6. Revert the patch

```bash
kubectl patch deploy atlas -n ntnx-flow --type='json' -p='[
  {"op":"remove","path":"/spec/template/spec/containers/0/command"},
  {"op":"remove","path":"/spec/template/spec/containers/0/args"}
]'

kubectl set image deploy/atlas \
  atlas=<original-image> -n ntnx-flow

kubectl rollout restart deploy/atlas -n ntnx-flow
kubectl rollout status deploy/atlas -n ntnx-flow
```

Only run `kubectl set image` when the original image also needs
restoring. Record that image before patching.

Important:

- Keep `sleep infinity` as PID 1 while using the patched Atlas.
- Do not delete the pod or restart the Deployment while the patch is
  active.
- The installed wheel is stored only in the current container's
  writable filesystem.
- Recreating the pod restores the original environment from the
  container image.

---

## Patch Hermes on SMSP

Hermes runs as a container image in `ntnx-flow`. The flow is: find the
CI-built image, transfer it to SMSP, load/push it to the Flow registry,
then update both the main and init containers.

### 1. Capture original image

Record this for rollback:

```bash
kubectl get deployment anc-hermes -n ntnx-flow \
  -o jsonpath='{.spec.template.spec.containers[?(@.name=="anc-hermes")].image}{"\n"}'
```

### 2. Get Docker image from CircleCI

1. Open **ci/circleci_enterprise: package**.
2. Open **Build and Push Docker Image**.
3. Locate the Docker push logs and identify the image tag.

The branch name is used as the Docker image tag. Example:

- Branch: `flex_scale_poc_7.7`
- Image tag: `flex_scale_poc_7.7`

The push log refers to a repository such as
`artifactory.dyn.ntnxdpro.com/canaveral-legacy-docker/...`.

### 3. Pull and export image (UBVM)

```bash
docker pull <artifactory-image>:<branch-name>
docker tag <artifactory-image>:<branch-name> hermes:debug
docker save hermes:debug -o hermes.tar
```

### 4. Copy image to SMSP

From the PC:

```bash
scp hermes.tar nutanix@<smsp-ip>:~/hermes.tar
ssh nutanix@<smsp-ip>
```

On SMSP:

```bash
export PATH=/home/nutanix/cluster/bin:$PATH

mspctl cluster ssh flow --copy \
  --src /home/nutanix/hermes.tar \
  --dst /home/nutanix/hermes.tar
```

### 5. Load, tag and push image

Set the Flow registry on SMSP, then run the commands through
`mspctl`:

```bash
REG=<flow-registry>:5000

mspctl cluster ssh flow --cmd \
  "sudo nerdctl --namespace k8s.io load -i /home/nutanix/hermes.tar"

mspctl cluster ssh flow --cmd \
  "sudo nerdctl --namespace k8s.io tag hermes:debug ${REG}/nutanix/atlas-hermes:debug"

mspctl cluster ssh flow --cmd \
  "sudo nerdctl --namespace k8s.io push ${REG}/nutanix/atlas-hermes:debug"
```

### 6. Update Hermes Deployment

Update both the main and init containers:

```bash
mspctl cluster ssh flow --cmd \
  "kubectl set image deployment/anc-hermes -n ntnx-flow \
  anc-hermes=${REG}/nutanix/atlas-hermes:debug \
  hermes-idf-init=${REG}/nutanix/atlas-hermes:debug"

mspctl cluster ssh flow --cmd \
  "kubectl rollout status deployment/anc-hermes -n ntnx-flow"

mspctl cluster ssh flow --cmd \
  "kubectl get pods -n ntnx-flow \
  -l app.kubernetes.io/name=anc-hermes -o wide"
```

### 7. Revert to original image

Restore both containers:

```bash
mspctl cluster ssh flow --cmd \
  "kubectl set image deployment/anc-hermes -n ntnx-flow \
  anc-hermes=<original-image> \
  hermes-idf-init=<original-image>"

mspctl cluster ssh flow --cmd \
  "kubectl rollout status deployment/anc-hermes -n ntnx-flow"
```

Or revert to the previous Deployment revision:

```bash
mspctl cluster ssh flow --cmd \
  "kubectl rollout undo deployment/anc-hermes -n ntnx-flow"
```

Important:

- Record the original image before patching.
- Ensure the image is available in the Flow registry before updating
  the Deployment.
- Update both the main and init containers.
- Verify rollout completion before testing.
- Use the recorded original image or previous Deployment revision for
  rollback.
