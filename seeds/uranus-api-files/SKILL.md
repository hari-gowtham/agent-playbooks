---
name: uranus-api-files
description: Accesses a configured Uranus API_files directory of Swagger/OpenAPI YAML files and uses them to construct and run Nutanix v4 API calls. Use when the user mentions Uranus api_files, API_files, Swagger files on Uranus, or asks to look up v4 API paths, request bodies, response schemas, or make API calls from those hosted specs.
---
# Uranus API Files

## Preferred human API reference (microseg)

For understanding Flow/microseg entity APIs while building repro
entities, use:

https://developers.internal.nutanix.com/api-reference?namespace=microseg&version=v4.4

Use Uranus YAML specs below to construct concrete curl/MCP calls.

## Download The Specs
The Swagger/OpenAPI YAML specs are hosted in a Uranus user directory.
Set `URANUS_API_FILES_URL` to the owner's API_files URL before downloading:
```bash
: "${URANUS_API_FILES_URL:?Set URANUS_API_FILES_URL to the Uranus API_files URL}"
mkdir -p "$HOME/.cache/cursor-uranus-api-files" && wget -nv -r -np -nH --cut-dirs=2 -e robots=off -A "*.yaml" -R "index.html*" -P "$HOME/.cache/cursor-uranus-api-files" "$URANUS_API_FILES_URL"
```
Read/search the downloaded files from:
`~/.cache/cursor-uranus-api-files/`
## Hosted specs
- `Nutanix Swagger V4.3 (VMM).yaml`
- `Swagger Cluster Management v4.3.yaml`
- `Swagger IAM v4.1.b3 (Users, Identities).yaml`
- `Swagger Lifecycle v4.3.yaml`
- `Swagger Microseg v4.3 (Flow).yaml`
- `Swagger Monitoring v4.3.yaml`
- `Swagger Multidomain v4.4 (Projects).yaml`
- `Swagger Networking v4.3.yaml`
- `Swagger Prism v4.3 (Categories).yaml`
- `Swagger Security v4.2.yaml`
## Default Credentials
Lab PCs in this environment use the default Nutanix admin account. Use these as the default unless the user provides others:
- `PC_USER=admin`
- `PC_PASS from learnings/runtime/secrets.local.yaml or user`
Export them at the start of a session:
```bash
export PC_USER=admin
# export PC_PASS from secrets.local.yaml — never commit
```
Override them when the user specifies different credentials, or when targeting a non-lab cluster.
## API Call Workflow
1. Search the cached YAML files for the resource name, operation id, path fragment, or field.
2. Read the matching YAML section and identify the HTTP method, path, required parameters, request body schema, and response schema.
3. Ask the user only for missing runtime inputs that aren't already covered: `PC_IP`, required path/query values, and body values for write calls. Credentials default to the lab admin above; only ask if the user indicates a non-default account.
4. Make the API call with `curl` using the path from the spec:
   ```bash
   curl -sk -u "$PC_USER:$PC_PASS" \
     -H "Content-Type: application/json" \
     -H "Accept: application/json" \
     "https://$PC_IP:9440/<api-path-from-spec>"
   ```
For mutating calls, write the JSON body to a file under the bug's
`scratch_dir` and use `--data-binary @<scratch_dir>/body.json`. Keep
the file there for cleanup with the worktree; do not use `/tmp`.
Do not copy these defaults into any file that gets committed to git or shared outside this UBVM.
## Safety
- Treat live API calls as cluster-changing operations when the method is not `GET`.
- Confirm intent before `POST`, `PUT`, `PATCH`, or `DELETE`.
- Use `-k` for lab PCs with self-signed certificates.
- Do not print passwords or write them to shell history.
