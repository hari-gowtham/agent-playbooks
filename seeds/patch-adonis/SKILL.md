---
name: patch-adonis
description: Patch the Adonis service on a PC. Automates building ntnx-api-flow and ntnx-api-prism-service, copying artifacts via SCP, and restarting services on the PC. Use when the user asks to patch adonis, deploy to a pc, or mentions patching adonis in a pc.
---
# Patch Adonis on PC

**SECRET SOURCE:** PC password from `~/agent-playbooks/learnings/runtime/secrets.local.yaml` (gitignored). Never commit passwords.

Automates building `ntnx-api-flow` and `ntnx-api-prism-service`, deploying artifacts to the target PC, and restarting services.

For runtime files that can be used without compilation or code
generation, prefer the direct replacement fast path in
`playbooks/patch-deploy.md`: back up originals under `~/backup/` on the
PC, replace the files, and restart as needed. Use this build/install
workflow only when direct replacement is not applicable or fails.

## Prerequisites
- Target PC IP address provided by the user.
- PC credentials: from learnings/runtime/secrets.local.yaml (gitignored)
- Both repos exist as siblings: `ntnx-api-flow/` and `ntnx-api-prism-service/`
## Known Environment Facts
- Java: `/usr/lib/jvm/java-21-openjdk-21.0.11.0.10-1.el8_10.x86_64` (Red Hat bumps the patch level periodically — verify with `ls /usr/lib/jvm/`; older `21.0.10.0.7-1.el8.x86_64` no longer exists)
- Two Maven installs are present:
  - `/usr/share/maven` → 3.5.4 (system default; **too old** for `maven-compiler-plugin:3.13.0` which needs 3.6.3+)
  - `/opt/apache-maven-3.9.9/bin/mvn` → 3.9.9 (**preferred** — handles 3.13.0 cleanly with no pom edits)
- Use the 3.9.9 binary explicitly so the compiler plugin in the LKG service-parent BOM works as-is and we don't have to fight pluginManagement inheritance.
- `genesis` and `cluster` are not on the default `PATH` when SSHing — always `source /etc/profile` first
- The microseg artifact dir lives at `~/api_artifacts/` (home-relative), **not** `/api_artifacts/`
---
## Workflow
### Step 1 — Build API Flow
1. In `ntnx-api-flow/microseg-api-codegen/pom.xml`, comment out the python SDK module using `StrReplace`:
   - **Before:** `<module>microseg-python-client-sdk</module>`
   - **After:** `<!-- <module>microseg-python-client-sdk</module> -->`
2. Build (use Maven 3.9.9 explicitly):
   ```bash
   export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-21.0.11.0.10-1.el8_10.x86_64 && \
   /opt/apache-maven-3.9.9/bin/mvn clean install -s settings.xml -Dmaven.test.skip=true
   ```
   Run from `ntnx-api-flow/`. This takes ~3-5 minutes. Check for `BUILD SUCCESS`.
---
### Step 2 — Build API Prism Service
1. Reset to latest main and create a working branch:
   ```bash
   git fetch origin main && git reset --hard origin/main && git checkout -b patch-adonis-$(date +%s)
   ```
2. In `ntnx-api-prism-service/pom.xml`, make ONE edit using `StrReplace`:
   **Set microseg version to SNAPSHOT** (exact version string will vary — read the file first):
   - **Before:** `<microseg-api-controller.version>17.6.0.XXX.XXXXXXXXXX-LKG-RELEASE</microseg-api-controller.version>`
   - **After:** `<microseg-api-controller.version>17.6.0-SNAPSHOT</microseg-api-controller.version>`
   No `maven-compiler-plugin` downgrade is needed when you build with Maven 3.9.9 below.
3. Build (use Maven 3.9.9 explicitly):
   ```bash
   export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-21.0.11.0.10-1.el8_10.x86_64 && \
   /opt/apache-maven-3.9.9/bin/mvn clean install -s settings.xml -Dmaven.test.skip=true
   ```
   Run from `ntnx-api-prism-service/`. Check for `BUILD SUCCESS` and confirm jar at `target/prism-service-17.6.0-SNAPSHOT.jar`.
---
### Step 3 — Deploy API Flow Artifacts to PC
1. Find the LKG release directory name (note: path is `~/api_artifacts/`, home-relative):
   ```bash
   sshpass -p '$PC_PASS' ssh -o StrictHostKeyChecking=no nutanix@<PC_IP> \
     'ls ~/api_artifacts/microseg/v4.r3/'
   ```
   Note the directory name, e.g. `microseg-api-definitions-17.6.0.236.1773591127-LKG-RELEASE`.
2. Before replacing an existing file, back it up under
   `~/backup/<ISSUE>/<timestamp>/` on the PC (use `patch-adonis` when
   there is no Jira key), preserving its original path. Verify the
   backup, then SCP the swagger protobuf file (from `ntnx-api-flow/`):
   ```bash
   sshpass -p '$PC_PASS' scp -o StrictHostKeyChecking=no \
     microseg-api-definitions/target/generated-api-artifacts/swagger-microseg-v4.r3-all.pb \
     nutanix@<PC_IP>:~/api_artifacts/microseg/v4.r3/<LKG_DIR>/
   ```
---
### Step 4 — Deploy API Prism Jar to PC
1. List what's currently in `~/adonis/lib/` so you know the exact filename to back up:
   ```bash
   sshpass -p '$PC_PASS' ssh -o StrictHostKeyChecking=no nutanix@<PC_IP> \
     'ls ~/adonis/lib/prism-service*.jar'
   ```
2. Back up the existing jar under `~/backup/<ISSUE>/<timestamp>/` on
   the PC (use `patch-adonis` when there is no Jira key), preserving
   its original path and metadata. Verify the backup before replacing
   the jar; do not rely on an in-place `.bak` as the only copy.
3. SCP the new jar (from `ntnx-api-prism-service/`):
   ```bash
   sshpass -p '$PC_PASS' scp -o StrictHostKeyChecking=no \
     target/prism-service-17.6.0-SNAPSHOT.jar \
     nutanix@<PC_IP>:~/adonis/lib/
   ```
---
### Step 5 — Restart Services on the PC
`genesis` and `cluster` are not on the default SSH PATH. Use `source /etc/profile`:
```bash
sshpass -p '$PC_PASS' ssh -o StrictHostKeyChecking=no nutanix@<PC_IP> \
  'source /etc/profile && genesis stop adonis && sleep 3 && cluster start'
```
Wait for `cluster start` to complete and confirm `Adonis UP` in the output.
---
## Common Errors and Fixes
| Error | Cause | Fix |
|-------|-------|-----|
| `PluginIncompatibleException: maven-compiler-plugin 3.13.0 requires Maven 3.6.3` | You invoked the system `mvn` (3.5.4) instead of the 3.9.9 install | Re-run with `/opt/apache-maven-3.9.9/bin/mvn` |
| `The JAVA_HOME environment variable is not defined correctly` | The exported `JAVA_HOME` path doesn't exist (Red Hat bumped the patch level) | `ls /usr/lib/jvm/` and update `JAVA_HOME` to the current `java-21-openjdk-21.0.X.Y...` directory |
| `Adonis crash loop: Failed to extract parameter names for RateLimiterEndpoint` | Compiled with wrong plugin version (3.6.x) — `-parameters` flag silently dropped when Lombok `annotationProcessorPaths` is present | Rebuild with `maven-compiler-plugin:3.8.1+` (Maven 3.9.9 already pulls in a compatible version) |
| `ls: cannot access '/api_artifacts/...'` | Path is home-relative, not absolute | Use `~/api_artifacts/` instead of `/api_artifacts/` |
| `genesis: command not found` | SSH doesn't load full PATH | Prefix with `source /etc/profile &&` |
| `cluster: command not found` | Same as above | Same fix |
| `BUILD FAILURE` in API Flow | Python SDK codegen fails | Ensure `microseg-python-client-sdk` module is commented out in `microseg-api-codegen/pom.xml` |
| SCP hangs or is slow | Large jar (~400MB) | Normal — wait up to 2 minutes |
