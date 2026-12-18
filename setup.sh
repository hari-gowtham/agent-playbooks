#!/usr/bin/env bash
set -euo pipefail
umask 077

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PLAYBOOK_DIR="${AGENT_SETUP_PLAYBOOK_DIR:-$SCRIPT_DIR}"
HARNESS_NAME="auto"
MCPS_ARG=""
MCPS_SET=0
NON_INTERACTIVE=0
DRY_RUN=0
SKIP_INSTALL=0
SKIP_VERIFY=0
HOME_OVERRIDE="${AGENT_SETUP_HOME:-}"
SELECTED_MCPS=""

DEFAULT_JIRA_URL="https://jira.nutanix.com"
DEFAULT_CONFLUENCE_URL="https://confluence.eng.nutanix.com:8443/"
DEFAULT_SOURCEGRAPH_URL="https://sourcegraph.ntnxdpro.com/.api/mcp"
DEFAULT_GERRIT_URL="https://nugerrit.ntnxdpro.com/"
ATLASS_IMAGE="ghcr.io/sooperset/mcp-atlassian:latest"

info() {
  printf '==> %s\n' "$*"
}

warn() {
  printf 'WARNING: %s\n' "$*" >&2
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: setup.sh [options]

Verify ~/main, discover local repos, and configure the portable MCP toolchain.

Options:
  --harness auto|opencode|cursor|claude
  --mcps all|none|comma-separated names
                       Names: atlassian, gerrit, sourcegraph, nutanix-v4
  --non-interactive    Use existing values and AGENT_SETUP_* environment values
  --dry-run            Show planned actions without writing or installing
  --skip-install       Configure files without installing dependencies
  --skip-verify        Skip local and network verification
  --home DIR           Override the resolved login home
  -h, --help           Show this help

Environment overrides for non-interactive use:
  AGENT_SETUP_USER_NAME, AGENT_SETUP_USER_EMAIL
  AGENT_SETUP_PC_SSH_TARGET, AGENT_SETUP_PC_SSH_PASSWORD
  AGENT_SETUP_JIRA_URL, AGENT_SETUP_JIRA_TOKEN
  AGENT_SETUP_CONFLUENCE_URL, AGENT_SETUP_CONFLUENCE_TOKEN
  AGENT_SETUP_SOURCEGRAPH_URL, AGENT_SETUP_SOURCEGRAPH_TOKEN
  AGENT_SETUP_GERRIT_USERNAME, AGENT_SETUP_GERRIT_TOKEN
  AGENT_SETUP_V4_HOST, AGENT_SETUP_V4_PORT, AGENT_SETUP_V4_USERNAME
  AGENT_SETUP_V4_PASSWORD, AGENT_SETUP_V4_INSECURE
  AGENT_SETUP_REPO_SCAN_ROOTS (colon-separated repo search roots)
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --harness)
        [[ $# -ge 2 ]] || die "--harness requires a value"
        HARNESS_NAME="$2"
        shift 2
        ;;
      --mcps)
        [[ $# -ge 2 ]] || die "--mcps requires a value"
        MCPS_ARG="$2"
        MCPS_SET=1
        shift 2
        ;;
      --non-interactive)
        NON_INTERACTIVE=1
        shift
        ;;
      --dry-run)
        DRY_RUN=1
        shift
        ;;
      --skip-install)
        SKIP_INSTALL=1
        shift
        ;;
      --skip-verify)
        SKIP_VERIFY=1
        shift
        ;;
      --home)
        [[ $# -ge 2 ]] || die "--home requires a value"
        HOME_OVERRIDE="$2"
        shift 2
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        die "Unknown argument: $1"
        ;;
    esac
  done

  case "$HARNESS_NAME" in
    auto|opencode|cursor|claude) ;;
    *)
      die "Invalid --harness value: $HARNESS_NAME"
      ;;
  esac
}

resolve_home() {
  local detected
  if [[ -n "$HOME_OVERRIDE" ]]; then
    REAL_HOME="$HOME_OVERRIDE"
  else
    detected="$(python3 - <<'PY'
import os
import pwd
print(pwd.getpwuid(os.getuid()).pw_dir)
PY
)"
    REAL_HOME="${detected:-${HOME:-}}"
  fi
  [[ -n "$REAL_HOME" ]] || die "Could not resolve the real home directory"
  [[ -d "$REAL_HOME" ]] || die "Home directory does not exist: $REAL_HOME"
  REAL_HOME="$(cd -- "$REAL_HOME" && pwd)"
  export HOME="$REAL_HOME"

  MAIN_DIR="${AGENT_SETUP_MAIN_DIR:-$REAL_HOME/main}"
  V4_DIR="${AGENT_SETUP_V4_DIR:-$REAL_HOME/ntnx-api-mcp-server}"
  GERRIT_DIR="${AGENT_SETUP_GERRIT_DIR:-$REAL_HOME/.cursor/mcp-servers/gerrit-mcp-server}"
  GERRIT_CONFIG="$GERRIT_DIR/gerrit_config.json"
  SCRATCH_DIR="${AGENT_SETUP_SCRATCH_DIR:-$REAL_HOME/agent-tmp}"
  CONFIG_DIR="${AGENT_SETUP_CONFIG_DIR:-$PLAYBOOK_DIR/config}"
  RUNTIME_DIR="${AGENT_SETUP_RUNTIME_DIR:-$PLAYBOOK_DIR/learnings/runtime}"
  PROJECT_MAP="${AGENT_SETUP_PROJECT_MAP:-$PLAYBOOK_DIR/config/project-map.yaml}"
  REPO_MAP="$CONFIG_DIR/project-map.local.yaml"
  USER_CONFIG="$CONFIG_DIR/user.local.yaml"
  MCP_SECRETS="$RUNTIME_DIR/mcp.secrets.local.yaml"
  PC_SECRETS="$RUNTIME_DIR/secrets.local.yaml"
  BACKUP_DIR="$SCRATCH_DIR/setup-backups/$(date +%Y%m%d-%H%M%S)"
}

config_tool() {
  python3 - "$@" <<'PY'
import base64
import json
import os
import re
import ssl
import sys
import tempfile
import urllib.error
import urllib.request


def fail(message):
    raise SystemExit("ERROR: " + message)


def read_text(path):
    try:
        with open(path, "r", encoding="utf-8") as handle:
            return handle.read()
    except FileNotFoundError:
        return ""


def atomic_write(path, text):
    directory = os.path.dirname(path)
    if directory:
        os.makedirs(directory, mode=0o700, exist_ok=True)
    fd, temp_path = tempfile.mkstemp(prefix=".tmp-", dir=directory or None, text=True)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(text)
            handle.flush()
            os.fsync(handle.fileno())
        os.chmod(temp_path, 0o600)
        os.replace(temp_path, path)
    except Exception:
        try:
            os.unlink(temp_path)
        except OSError:
            pass
        raise


def yaml_value(value):
    if value is None:
        return '""'
    return json.dumps(str(value), ensure_ascii=False)


def unquote(value):
    value = value.strip()
    if not value:
        return ""
    if value.startswith('"'):
        try:
            parsed, _ = json.JSONDecoder().raw_decode(value)
            return str(parsed)
        except Exception:
            pass
    if value.startswith("'"):
        match = re.match(r"^'((?:[^']|'')*)'", value)
        if match:
            return match.group(1).replace("''", "'")
    value = re.split(r"\s+#", value, maxsplit=1)[0].rstrip()
    return value


def mapping_get(path, dotted):
    target = dotted.split(".")
    stack = []
    for raw in read_text(path).splitlines():
        if not raw.strip() or raw.lstrip().startswith("#"):
            continue
        indent = len(raw) - len(raw.lstrip(" "))
        stripped = raw.strip()
        if stripped.startswith("-"):
            continue
        match = re.match(r"^([A-Za-z0-9_.-]+):(?:\s*(.*))?$", stripped)
        if not match:
            continue
        key = match.group(1)
        value = match.group(2)
        while stack and indent <= stack[-1][0]:
            stack.pop()
        current = [item[1] for item in stack]
        if value is None or value == "":
            if current + [key] == target:
                return ""
            stack.append((indent, key))
            continue
        if current + [key] == target:
            return unquote(value)
    return ""


def section_bounds(lines, section):
    start = None
    for index, line in enumerate(lines):
        if re.match(r"^" + re.escape(section) + r":\s*(?:#.*)?$", line):
            start = index
            break
    if start is None:
        return None
    end = len(lines)
    for index in range(start + 1, len(lines)):
        line = lines[index]
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        indent = len(line) - len(line.lstrip(" "))
        if indent == 0:
            end = index
            break
    return start, end


def mapping_upsert(path, section, entries):
    text = read_text(path)
    lines = text.splitlines()
    bounds = section_bounds(lines, section)
    if bounds is None:
        if lines and lines[-1].strip():
            lines.append("")
        lines.append(section + ":")
        start = len(lines) - 1
        end = len(lines)
    else:
        start, end = bounds
    child_indent = "  "
    for index in range(start + 1, end):
        line = lines[index]
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        indent = len(line) - len(line.lstrip(" "))
        if indent > 0:
            child_indent = line[:indent]
            break
    for key, value in entries:
        replacement = child_indent + key + ": " + yaml_value(value)
        found = None
        for index in range(start + 1, end):
            line = lines[index]
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            match = re.match(r"^(\s*)" + re.escape(key) + r":(?:\s*.*)?$", line)
            if match:
                found = index
                break
        if found is None:
            lines.insert(end, replacement)
            end += 1
        else:
            lines[found] = replacement
    updated = "\n".join(lines) + "\n"
    if updated != text:
        atomic_write(path, updated)


def pc_blocks(lines, start, end):
    blocks = []
    index = start + 1
    while index < end:
        match = re.match(r"^([ \t]*)-[ \t]+(.*)$", lines[index])
        if not match:
            index += 1
            continue
        block_start = index
        index += 1
        while index < end:
            if re.match(r"^[ \t]*-[ \t]+", lines[index]):
                break
            index += 1
        blocks.append((block_start, index))
    return blocks


def block_data(lines, start, end):
    data = {}
    for index in range(start, end):
        line = lines[index]
        match = re.match(r"^[ \t]*(?:-[ \t]+)?([A-Za-z0-9_.-]+):(?:\s*(.*))?$", line)
        if match:
            data[match.group(1)] = unquote(match.group(2) or "")
    return data


def pc_secret_get(path, host, field):
    lines = read_text(path).splitlines()
    bounds = section_bounds(lines, "pcs")
    if bounds is None:
        return ""
    for start, end in pc_blocks(lines, bounds[0], bounds[1]):
        data = block_data(lines, start, end)
        if data.get("host", "") == host:
            return data.get(field, "")
    return ""


def pc_secret_upsert(path, host, user, password, name, notes):
    text = read_text(path)
    lines = text.splitlines()
    bounds = section_bounds(lines, "pcs")
    values = {
        "host": host,
        "user": user,
        "password": password,
        "notes": notes,
    }
    if bounds is None:
        if lines and lines[-1].strip():
            lines.append("")
        lines.append("pcs:")
        section_start = len(lines) - 1
        section_end = len(lines)
        blocks = []
    else:
        section_start, section_end = bounds
        blocks = pc_blocks(lines, section_start, section_end)
    matched = None
    for start, end in blocks:
        data = block_data(lines, start, end)
        if data.get("host", "") == host or data.get("name", "") == name:
            matched = (start, end, data)
            break
    if matched is None:
        insert_at = section_end
        item = [
            "  - name: " + yaml_value(name),
            "    host: " + yaml_value(host),
            "    user: " + yaml_value(user),
            "    password: " + yaml_value(password),
            "    notes: " + yaml_value(notes),
        ]
        lines[insert_at:insert_at] = item
    else:
        start, end, data = matched
        for key, value in values.items():
            found = None
            for index in range(start, end):
                match = re.match(r"^(\s*)(?:-\s+)?" + re.escape(key) + r":(?:\s*.*)?$", lines[index])
                if match:
                    found = index
                    break
            if found is None:
                indent = "    "
                for index in range(start + 1, end):
                    if lines[index].strip():
                        indent = lines[index][:len(lines[index]) - len(lines[index].lstrip(" "))]
                        break
                lines.insert(end, indent + key + ": " + yaml_value(value))
                end += 1
            else:
                prefix = lines[found][:len(lines[found]) - len(lines[found].lstrip(" "))]
                if found == start and re.match(r"^\s*-", lines[found]):
                    prefix += "- "
                lines[found] = prefix + key + ": " + yaml_value(value)
        if "name" not in data:
            indent = "    "
            lines.insert(start + 1, indent + "name: " + yaml_value(name))
    updated = "\n".join(lines) + "\n"
    if updated != text:
        atomic_write(path, updated)


def json_load(path):
    text = read_text(path)
    if not text.strip():
        return {}
    try:
        value = json.loads(text)
    except Exception as exc:
        fail("Invalid JSON in " + path + ": " + str(exc))
    if not isinstance(value, dict):
        fail("Expected a JSON object in " + path)
    return value


def json_write(path, value):
    atomic_write(path, json.dumps(value, indent=2, ensure_ascii=False) + "\n")


def gerrit_field(path, field):
    data = json_load(path)
    if field == "base_url":
        return str(data.get("default_gerrit_base_url", ""))
    hosts = data.get("gerrit_hosts")
    if not isinstance(hosts, list) or not hosts:
        return ""
    selected = None
    base_url = str(data.get("default_gerrit_base_url", ""))
    for host in hosts:
        if isinstance(host, dict) and str(host.get("external_url", "")).rstrip("/") == base_url.rstrip("/"):
            selected = host
            break
    if selected is None and isinstance(hosts[0], dict):
        selected = hosts[0]
    if not isinstance(selected, dict):
        return ""
    auth = selected.get("authentication")
    if not isinstance(auth, dict):
        return ""
    if field == "username":
        return str(auth.get("username", ""))
    if field == "token":
        return str(auth.get("auth_token", ""))
    return ""


def gerrit_write(path, base_url, username, token):
    data = json_load(path)
    data["default_gerrit_base_url"] = base_url
    hosts = data.get("gerrit_hosts")
    if not isinstance(hosts, list):
        hosts = []
        data["gerrit_hosts"] = hosts
    selected = None
    for host in hosts:
        if isinstance(host, dict) and str(host.get("external_url", "")).rstrip("/") == base_url.rstrip("/"):
            selected = host
            break
    if selected is None:
        selected = {
            "name": "Nutanix Gerrit (nugerrit)",
            "external_url": base_url,
        }
        hosts.append(selected)
    selected["external_url"] = base_url
    auth = selected.get("authentication")
    if not isinstance(auth, dict):
        auth = {}
        selected["authentication"] = auth
    auth["type"] = "http_basic"
    auth["username"] = username
    auth["auth_token"] = token
    json_write(path, data)


def harness_entry(path, fmt, name):
    data = json_load(path)
    if fmt == "opencode":
        container = data.get("mcp", {})
        if isinstance(container, dict):
            entry = container.get(name, {})
            if isinstance(entry, dict):
                return entry
        return {}
    if fmt == "opencode-v2":
        container = data.get("mcp", {})
        if isinstance(container, dict):
            servers = container.get("servers", {})
            if isinstance(servers, dict):
                entry = servers.get(name, {})
                if isinstance(entry, dict):
                    return entry
        return {}
    container = data.get("mcpServers", {})
    if isinstance(container, dict):
        entry = container.get(name, {})
        if isinstance(entry, dict):
            return entry
    return {}


def harness_env_get(path, fmt, name, field):
    entry = harness_entry(path, fmt, name)
    if fmt in ("opencode", "opencode-v2"):
        env = entry.get("environment", {})
    else:
        env = entry.get("env", {})
    if isinstance(env, dict) and field in env:
        return str(env[field])
    return ""


def deep_merge(existing, updates):
    result = dict(existing)
    for key, value in updates.items():
        if isinstance(value, dict) and isinstance(result.get(key), dict):
            result[key] = deep_merge(result[key], value)
        else:
            result[key] = value
    return result


def docker_args(with_name):
    args = ["run", "-i", "--rm", "--stop-timeout", "5", "--init"]
    if with_name:
        args.extend(["--name", "mcp-atlassian"])
    args.extend([
        "-e", "CONFLUENCE_URL",
        "-e", "CONFLUENCE_PERSONAL_TOKEN",
        "-e", "JIRA_URL",
        "-e", "JIRA_PERSONAL_TOKEN",
        os.environ["ATLASS_IMAGE"],
    ])
    return args


def harness_merge(path, fmt, selected):
    data = json_load(path)
    selected_names = [item for item in selected.split(",") if item]
    jira_url = os.environ.get("JIRA_URL", "")
    confluence_url = os.environ.get("CONFLUENCE_URL", "")
    atlassian_env = {
        "CONFLUENCE_URL": confluence_url,
        "CONFLUENCE_PERSONAL_TOKEN": os.environ.get("CONFLUENCE_TOKEN", ""),
        "JIRA_URL": jira_url,
        "JIRA_PERSONAL_TOKEN": os.environ.get("JIRA_TOKEN", ""),
        "MCP_VERY_VERBOSE": "true",
        "MCP_LOGGING_STDOUT": "true",
    }
    v4_env = {
        "PC_HOST": os.environ.get("V4_HOST", ""),
        "PC_PORT": os.environ.get("V4_PORT", "9440"),
        "PC_INSECURE": os.environ.get("V4_INSECURE", "false"),
        "ARTIFACTS_DIR": os.environ.get("V4_ARTIFACTS", ""),
        "LOG_DIR": os.environ.get("V4_LOGS", ""),
        "PC_USERNAME": os.environ.get("V4_USERNAME", ""),
        "PC_PASSWORD": os.environ.get("V4_PASSWORD", ""),
    }
    gerrit_env = {
        "PYTHONPATH": os.environ.get("GERRIT_DIR", "") + "/",
        "GERRIT_CONFIG_PATH": os.environ.get("GERRIT_CONFIG", ""),
    }
    sourcegraph_headers = {
        "Authorization": "token " + os.environ.get("SOURCEGRAPH_TOKEN", ""),
    }
    desired = {}
    for name in selected_names:
        if name == "atlassian":
            if fmt in ("opencode", "opencode-v2"):
                desired["mcp-atlassian"] = {
                    "type": "local",
                    "command": ["docker"] + docker_args(False),
                    "environment": atlassian_env,
                }
            else:
                desired["mcp-atlassian"] = {
                    "command": "docker",
                    "args": docker_args(fmt == "cursor"),
                    "env": atlassian_env,
                }
        elif name == "sourcegraph":
            if fmt in ("opencode", "opencode-v2"):
                desired["sourcegraph"] = {
                    "type": "remote",
                    "url": os.environ.get("SOURCEGRAPH_URL", ""),
                    "headers": sourcegraph_headers,
                }
                if fmt == "opencode-v2":
                    desired["sourcegraph"]["oauth"] = False
            else:
                desired["sourcegraph"] = {
                    "url": os.environ.get("SOURCEGRAPH_URL", ""),
                    "type": "http",
                    "headers": sourcegraph_headers,
                }
        elif name == "gerrit":
            command = os.environ.get("GERRIT_PYTHON", "")
            args = [os.environ.get("GERRIT_MAIN", ""), "stdio"]
            if fmt in ("opencode", "opencode-v2"):
                desired["gerrit"] = {
                    "type": "local",
                    "command": [command] + args,
                    "environment": gerrit_env,
                }
            else:
                desired["gerrit"] = {
                    "command": command,
                    "args": args,
                    "env": gerrit_env,
                }
        elif name == "nutanix-v4":
            command = os.environ.get("V4_BINARY", "")
            args = ["serve-stdio"]
            if fmt in ("opencode", "opencode-v2"):
                desired["nutanix-v4-mcp"] = {
                    "type": "local",
                    "command": [command] + args,
                    "environment": v4_env,
                }
            else:
                desired["nutanix-v4-mcp"] = {
                    "command": command,
                    "args": args,
                    "env": v4_env,
                }
    if fmt == "opencode":
        container = data.get("mcp")
        if not isinstance(container, dict):
            container = {}
            data["mcp"] = container
    elif fmt == "opencode-v2":
        container = data.get("mcp")
        if not isinstance(container, dict):
            container = {}
            data["mcp"] = container
        servers = container.get("servers")
        if not isinstance(servers, dict):
            servers = {}
            container["servers"] = servers
        container = servers
    else:
        container = data.get("mcpServers")
        if not isinstance(container, dict):
            container = {}
            data["mcpServers"] = container
    for name, updates in desired.items():
        existing = container.get(name)
        if not isinstance(existing, dict):
            existing = {}
        if fmt == "opencode":
            updates["enabled"] = existing.get("enabled", True)
        elif fmt == "opencode-v2":
            updates["disabled"] = existing.get("disabled", False)
        container[name] = deep_merge(existing, updates)
    json_write(path, data)


def gerrit_patch(path):
    pyproject = os.path.join(path, "pyproject.toml")
    text = read_text(pyproject)
    if text:
        updated = text.replace('requires-python = ">=3.12"', 'requires-python = ">=3.11"')
        if updated != text:
            atomic_write(pyproject, updated)
    main = os.path.join(path, "gerrit_mcp_server", "main.py")
    text = read_text(main)
    if not text:
        fail("Missing Gerrit server source: " + main)
    updated = text.replace('{" ".join(command)}', "{' '.join(command)}")
    updated = updated.replace('{change["_number"]}', "{change['_number']}")
    updated = updated.replace('{change["subject"]}', "{change['subject']}")
    if updated != text:
        atomic_write(main, updated)


def verify_gerrit():
    base_url = os.environ.get("GERRIT_BASE_URL", "").rstrip("/")
    username = os.environ.get("GERRIT_USERNAME", "")
    token = os.environ.get("GERRIT_TOKEN", "")
    request = urllib.request.Request(base_url + "/a/accounts/self")
    credentials = base64.b64encode((username + ":" + token).encode()).decode()
    request.add_header("Authorization", "Basic " + credentials)
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            code = response.getcode()
    except urllib.error.HTTPError as exc:
        code = exc.code
    except Exception as exc:
        fail("Gerrit verification failed: " + str(exc))
    if code != 200:
        fail("Gerrit authentication failed with HTTP %s" % code)
    print("Gerrit authentication verified")


def verify_sourcegraph():
    url = os.environ.get("SOURCEGRAPH_URL", "")
    token = os.environ.get("SOURCEGRAPH_TOKEN", "")
    request = urllib.request.Request(url)
    request.add_header("Authorization", "token " + token)
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            code = response.getcode()
    except urllib.error.HTTPError as exc:
        code = exc.code
    except Exception as exc:
        fail("Sourcegraph verification failed: " + str(exc))
    if code not in (200, 204, 405):
        fail("Sourcegraph endpoint returned HTTP %s" % code)
    print("Sourcegraph endpoint verified")


def repo_map_config(path):
    names = set(["main"])
    default_paths = {}
    aliases = {}
    component_repo = ""
    last_repo = ""
    for raw in read_text(path).splitlines():
        if not raw.strip() or raw.lstrip().startswith("#"):
            continue
        match = re.match(r"^\s*(?:-[ \t]+)?([A-Za-z0-9_.-]+):(?:\s*(.*))?$", raw)
        if not match:
            continue
        key = match.group(1)
        value = unquote(match.group(2) or "")
        if key in ("primary_repo", "via_repo", "repo", "updates"):
            if value:
                names.add(value)
                last_repo = value
                if key == "primary_repo":
                    component_repo = value
        elif key in ("local_path", "updates_local_path") and value and last_repo:
            default_paths.setdefault(last_repo, []).append(value)
        elif key == "path" and value and component_repo:
            aliases.setdefault(component_repo, set()).add(os.path.basename(value.rstrip("/")))
    return names, default_paths, aliases


def local_repo_map(path):
    entries = {}
    in_repositories = False
    current = ""
    for raw in read_text(path).splitlines():
        if not raw.strip() or raw.lstrip().startswith("#"):
            continue
        indent = len(raw) - len(raw.lstrip(" "))
        match = re.match(r"^([A-Za-z0-9_.-]+):(?:\s*(.*))?$", raw.strip())
        if not match:
            continue
        key = match.group(1)
        value = unquote(match.group(2) or "")
        if not in_repositories:
            if indent == 0 and key == "repositories":
                in_repositories = True
            continue
        if indent == 0:
            break
        if indent == 2:
            current = ""
            if value:
                entries[key] = value
            else:
                entries.setdefault(key, "")
                current = key
        elif key == "path" and current:
            entries[current] = value
    return entries


def repo_path_normalize(path, home):
    path = path.strip()
    if path == "~":
        path = home
    elif path.startswith("~/"):
        path = os.path.join(home, path[2:])
    elif not os.path.isabs(path):
        path = os.path.join(home, path)
    return os.path.abspath(path)


def is_git_checkout(path):
    if not os.path.isdir(path):
        return False
    git_path = os.path.join(path, ".git")
    if os.path.isdir(git_path) or os.path.isfile(git_path):
        return True
    return (
        os.path.isfile(os.path.join(path, "HEAD"))
        and os.path.isdir(os.path.join(path, "objects"))
        and os.path.isdir(os.path.join(path, "refs"))
    )


def git_remote_names(path):
    git_path = os.path.join(path, ".git")
    config_paths = []
    if os.path.isdir(git_path):
        config_paths.append(os.path.join(git_path, "config"))
    elif os.path.isfile(git_path):
        gitdir = ""
        for line in read_text(git_path).splitlines():
            if line.startswith("gitdir:"):
                gitdir = line.split(":", 1)[1].strip()
                break
        if gitdir:
            if not os.path.isabs(gitdir):
                gitdir = os.path.join(path, gitdir)
            config_paths.append(os.path.join(gitdir, "config"))
            common = read_text(os.path.join(gitdir, "commondir")).strip()
            if common:
                if not os.path.isabs(common):
                    common = os.path.join(gitdir, common)
                config_paths.append(os.path.join(common, "config"))
    names = set()
    for config_path in config_paths:
        for line in read_text(config_path).splitlines():
            match = re.match(r"^\s*url\s*=\s*(.+?)\s*$", line)
            if not match:
                continue
            remote = match.group(1).rstrip("/")
            if remote.endswith(".git"):
                remote = remote[:-4]
            name = re.split(r"[/:]", remote)[-1]
            if name:
                names.add(name)
    return names


def repo_scan_roots(home):
    configured = os.environ.get("REPO_SCAN_ROOTS", "")
    if configured:
        candidates = configured.split(":")
    else:
        candidates = [home, "/workspace", "/workspaces", "/src", "/repos", "/opt", "/data"]
    roots = []
    seen = set()
    for candidate in candidates:
        candidate = candidate.strip()
        if not candidate:
            continue
        path = repo_path_normalize(candidate, home)
        if not os.path.isdir(path):
            continue
        identity = os.path.realpath(path)
        if identity in seen:
            continue
        seen.add(identity)
        roots.append(path)
    return roots


def discover_repos():
    project_map = sys.argv[2]
    local_map = sys.argv[3]
    home = sys.argv[4]
    dry_run = os.environ.get("REPO_SCAN_DRY_RUN", "0") == "1"
    main_dir = os.environ.get("MAIN_DIR", "")
    repo_names, default_paths, aliases = repo_map_config(project_map)
    existing = local_repo_map(local_map)
    targets = set(repo_names)
    targets.update(existing)
    found = dict((name, []) for name in targets)

    def add_found(name, path):
        if name not in found:
            return
        normalized = os.path.abspath(path)
        if normalized not in found[name]:
            found[name].append(normalized)

    for name in targets:
        for mapped in default_paths.get(name, []):
            path = repo_path_normalize(mapped, home)
            if is_git_checkout(path):
                add_found(name, path)
        home_checkout = os.path.join(home, name)
        if is_git_checkout(home_checkout):
            add_found(name, home_checkout)
    if main_dir and is_git_checkout(main_dir):
        add_found("main", main_dir)

    skipped = set([
        ".git", "node_modules", "__pycache__", ".venv", "venv", ".cache",
        ".npm", ".m2", ".gradle", "Library", "Caches", "build", "dist",
        "target", "vendor",
    ])
    max_depth = 6
    seen_directories = set()
    for root in repo_scan_roots(home):
        root = os.path.abspath(root)
        for current, directories, files in os.walk(root, topdown=True, followlinks=False):
            relative = os.path.relpath(current, root)
            depth = 0 if relative == "." else relative.count(os.sep) + 1
            has_git = ".git" in directories or ".git" in files
            directories[:] = [
                name for name in directories
                if name not in skipped and not name.startswith(".")
            ]
            if depth >= max_depth:
                directories[:] = []
            identity = os.path.realpath(current)
            if identity in seen_directories:
                directories[:] = []
                continue
            seen_directories.add(identity)
            if not has_git:
                continue
            if not is_git_checkout(current):
                continue
            basename = os.path.basename(current)
            matched = set([basename])
            matched.update(git_remote_names(current))
            for name in targets:
                if basename in aliases.get(name, set()):
                    matched.add(name)
            for name in targets.intersection(matched):
                add_found(name, current)

    selected = {}
    for name in sorted(targets):
        existing_path = existing.get(name, "")
        normalized_existing = repo_path_normalize(existing_path, home) if existing_path else ""
        if normalized_existing and is_git_checkout(normalized_existing):
            selected[name] = normalized_existing
            continue
        defaults = []
        if name == "main" and main_dir:
            defaults.append(main_dir)
        defaults.extend(default_paths.get(name, []))
        defaults.append(os.path.join(home, name))
        chosen = ""
        for candidate in defaults:
            path = repo_path_normalize(candidate, home)
            if is_git_checkout(path):
                chosen = path
                break
        if not chosen and found.get(name):
            chosen = sorted(found[name], key=lambda item: (item.count(os.sep), len(item), item))[0]
        if not chosen and normalized_existing:
            chosen = normalized_existing
        if chosen:
            selected[name] = chosen

    lines = [
        "# Machine-local repository locations discovered by setup.sh.",
        "# Overrides local_path values from config/project-map.yaml; do not commit.",
        "repositories:",
    ]
    for name in sorted(selected):
        lines.append("  " + name + ":")
        lines.append("    path: " + json.dumps(selected[name], ensure_ascii=False))
    updated = "\n".join(lines) + "\n"
    changed = read_text(local_map) != updated
    for name in sorted(selected):
        print("  %s: %s" % (name, selected[name]))
    missing = sorted(name for name in repo_names if name not in selected)
    if missing:
        print("Not found locally: " + ", ".join(missing))
    if dry_run:
        if changed:
            print("[dry-run] write local repo map: " + local_map)
        else:
            print("Local repo map already current: " + local_map)
    elif changed:
        atomic_write(local_map, updated)
        print("Wrote local repo map: " + local_map)
    else:
        print("Local repo map already current: " + local_map)


action = sys.argv[1]
if action == "yaml-get":
    print(mapping_get(sys.argv[2], sys.argv[3]), end="")
elif action == "user-write":
    mapping_upsert(sys.argv[2], "user", [
        ("name", os.environ.get("USER_NAME", "")),
        ("email", os.environ.get("USER_EMAIL", "")),
    ])
    mapping_upsert(sys.argv[2], "pc", [
        ("ssh_target", os.environ.get("PC_SSH_TARGET", "")),
    ])
elif action == "pc-secret-get":
    print(pc_secret_get(sys.argv[2], sys.argv[3], sys.argv[4]), end="")
elif action == "pc-secret-upsert":
    pc_secret_upsert(
        sys.argv[2],
        os.environ.get("PC_HOST", ""),
        os.environ.get("PC_SSH_USER", ""),
        os.environ.get("PC_SSH_PASSWORD", ""),
        os.environ.get("PC_NAME", "default-lab-pc"),
        os.environ.get("PC_NOTES", "Default lab PC for repro/patch"),
    )
elif action == "mcp-secrets-write":
    path = sys.argv[2]
    selected = os.environ.get("SELECTED_MCPS", "").split(",")
    if "atlassian" in selected:
        mapping_upsert(path, "atlassian", [
            ("confluence_url", os.environ.get("CONFLUENCE_URL", "")),
            ("confluence_personal_token", os.environ.get("CONFLUENCE_TOKEN", "")),
            ("jira_url", os.environ.get("JIRA_URL", "")),
            ("jira_personal_token", os.environ.get("JIRA_TOKEN", "")),
        ])
    if "sourcegraph" in selected:
        mapping_upsert(path, "sourcegraph", [
            ("url", os.environ.get("SOURCEGRAPH_URL", "")),
            ("access_token", os.environ.get("SOURCEGRAPH_TOKEN", "")),
        ])
    mapping_upsert(path, "flow_mcp", [
        ("ssh_target", os.environ.get("PC_SSH_TARGET", "")),
    ])
    if "nutanix-v4" in selected:
        mapping_upsert(path, "nutanix_v4_mcp", [
            ("pc_host", os.environ.get("V4_HOST", "")),
            ("pc_port", os.environ.get("V4_PORT", "9440")),
            ("pc_username", os.environ.get("V4_USERNAME", "")),
            ("pc_password", os.environ.get("V4_PASSWORD", "")),
        ])
    if "gerrit" in selected:
        mapping_upsert(path, "gerrit", [
            ("config_path", os.environ.get("GERRIT_CONFIG", "")),
        ])
elif action == "gerrit-get":
    print(gerrit_field(sys.argv[2], sys.argv[3]), end="")
elif action == "gerrit-write":
    gerrit_write(
        sys.argv[2],
        os.environ.get("GERRIT_BASE_URL", ""),
        os.environ.get("GERRIT_USERNAME", ""),
        os.environ.get("GERRIT_TOKEN", ""),
    )
elif action == "harness-env-get":
    print(harness_env_get(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]), end="")
elif action == "harness-merge":
    harness_merge(sys.argv[2], sys.argv[3], os.environ.get("SELECTED_MCPS", ""))
elif action == "gerrit-patch":
    gerrit_patch(sys.argv[2])
elif action == "verify-gerrit":
    verify_gerrit()
elif action == "verify-sourcegraph":
    verify_sourcegraph()
elif action == "repo-discover":
    discover_repos()
else:
    fail("Unknown helper action: " + action)
PY
}

backup_file() {
  local source="$1"
  local label="$2"
  [[ -f "$source" ]] || return 0
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] backup %s\n' "$source"
    return 0
  fi
  mkdir -p "$BACKUP_DIR"
  cp -p "$source" "$BACKUP_DIR/${label}-$(basename "$source")"
}

run_cmd() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run]'
    printf ' %q' "$@"
    printf '\n'
    return 0
  fi
  "$@"
}

add_harness() {
  case " $DETECTED_HARNESSES " in
    *" $1 "*) ;;
    *) DETECTED_HARNESSES="${DETECTED_HARNESSES:+$DETECTED_HARNESSES }$1" ;;
  esac
}

process_harnesses() {
  local pid="$PPID"
  local depth=0
  local args=""
  local parent=""
  while [[ "$pid" =~ ^[0-9]+$ ]] && [[ "$pid" -gt 1 ]] && [[ "$depth" -lt 25 ]]; do
    args="$(ps -o args= -p "$pid" 2>/dev/null || true)"
    case "$args" in
      *opencode*|*OpenCode*) add_harness opencode ;;
    esac
    case "$args" in
      *cursor*|*Cursor*) add_harness cursor ;;
    esac
    case "$args" in
      *claude*|*Claude*) add_harness claude ;;
    esac
    parent="$(ps -o ppid= -p "$pid" 2>/dev/null || true)"
    parent="${parent//[[:space:]]/}"
    [[ -n "$parent" && "$parent" != "$pid" ]] || break
    pid="$parent"
    depth=$((depth + 1))
  done
}

detect_harness() {
  if [[ "$HARNESS_NAME" != "auto" ]]; then
    HARNESS="$HARNESS_NAME"
    return 0
  fi
  DETECTED_HARNESSES=""
  [[ -n "${OPENCODE:-}${OPENCODE_PID:-}" ]] && add_harness opencode
  [[ -n "${CLAUDECODE:-}${CLAUDE_CODE_ENTRYPOINT:-}" ]] && add_harness claude
  [[ -n "${CURSOR_TRACE_ID:-}${CURSOR_AGENT:-}" ]] && add_harness cursor
  if [[ -z "$DETECTED_HARNESSES" ]]; then
    process_harnesses
  fi
  case "$DETECTED_HARNESSES" in
    "")
      if [[ "$NON_INTERACTIVE" -eq 1 ]]; then
        die "Could not detect the harness. Pass --harness explicitly."
      fi
      prompt_harness
      ;;
    opencode|cursor|claude)
      HARNESS="$DETECTED_HARNESSES"
      info "Detected harness: $HARNESS"
      ;;
    *)
      if [[ "$NON_INTERACTIVE" -eq 1 ]]; then
        die "Multiple harnesses detected ($DETECTED_HARNESSES). Pass --harness explicitly."
      fi
      prompt_harness
      ;;
  esac
}

prompt_harness() {
  local detected="$DETECTED_HARNESSES"
  local input=""
  while true; do
    if [[ -n "$detected" ]]; then
      printf 'Multiple harnesses detected (%s). Choose one [opencode/cursor/claude]: ' "$detected" >&2
    else
      printf 'Harness not detected. Choose one [opencode/cursor/claude]: ' >&2
    fi
    IFS= read -r input
    case "$input" in
      opencode|cursor|claude)
        HARNESS="$input"
        return 0
        ;;
      *) warn "Enter opencode, cursor, or claude." ;;
    esac
  done
}

normalize_mcps() {
  local raw="$1"
  local item=""
  raw="${raw// /,}"
  if [[ "$raw" == "all" ]]; then
    SELECTED_MCPS="atlassian,gerrit,sourcegraph,nutanix-v4"
    return 0
  fi
  if [[ "$raw" == "none" ]]; then
    SELECTED_MCPS=""
    return 0
  fi
  [[ "$raw" =~ ^[A-Za-z0-9_,-]+$ ]] || die "Invalid MCP selection: $raw"
  for item in ${raw//,/ }; do
    case "$item" in
      1|atlassian|jira|confluence)
        add_mcp atlassian
        ;;
      2|gerrit)
        add_mcp gerrit
        ;;
      3|sourcegraph|sg)
        add_mcp sourcegraph
        ;;
      4|v4|nutanix-v4|nutanix_v4|nutanix-v4-mcp)
        add_mcp nutanix-v4
        ;;
      *) die "Unknown MCP: $item" ;;
    esac
  done
}

add_mcp() {
  case ",${SELECTED_MCPS}," in
    *",$1,"*) ;;
    *) SELECTED_MCPS="${SELECTED_MCPS:+$SELECTED_MCPS,}$1" ;;
  esac
}

select_mcps() {
  local input=""
  if [[ "$MCPS_SET" -eq 1 ]]; then
    normalize_mcps "$MCPS_ARG"
  elif [[ "$NON_INTERACTIVE" -eq 1 ]]; then
    normalize_mcps all
  else
    cat >&2 <<'EOF'
Available MCPs:
  1) atlassian  Jira + Confluence (Docker)
  2) gerrit     nugerrit review server (local Python)
  3) sourcegraph Remote Sourcegraph search
  4) nutanix-v4 Nutanix v4 API server (local Python)
EOF
    printf 'MCPs to configure [all]: ' >&2
    IFS= read -r input
    normalize_mcps "${input:-all}"
  fi
  info "Selected MCPs: ${SELECTED_MCPS:-none}"
}

is_selected() {
  case ",$SELECTED_MCPS," in
    *",$1,"*) return 0 ;;
    *) return 1 ;;
  esac
}

prompt_value() {
  local label="$1"
  local default_value="$2"
  local secret="$3"
  local required="$4"
  local env_name="${5:-}"
  local provided=""
  local input=""
  if [[ -n "$env_name" ]]; then
    provided="${!env_name-}"
  fi
  if [[ "$NON_INTERACTIVE" -eq 1 ]]; then
    if [[ -n "$provided" ]]; then
      REPLY="$provided"
      return 0
    fi
    if [[ -n "$default_value" ]]; then
      REPLY="$default_value"
      return 0
    fi
    if [[ "$required" == "required" ]]; then
      die "$label is required in non-interactive mode"
    fi
    REPLY=""
    return 0
  fi
  while true; do
    if [[ "$secret" == "secret" ]]; then
      if [[ -n "$default_value" ]]; then
        printf '%s [press Enter to keep existing]: ' "$label" >&2
      else
        printf '%s: ' "$label" >&2
      fi
      IFS= read -r -s input
      printf '\n' >&2
    else
      if [[ -n "$default_value" ]]; then
        printf '%s [%s]: ' "$label" "$default_value" >&2
      else
        printf '%s: ' "$label" >&2
      fi
      IFS= read -r input
    fi
    if [[ -z "$input" ]]; then
      input="$default_value"
    fi
    if [[ -n "$input" || "$required" != "required" ]]; then
      REPLY="$input"
      return 0
    fi
    warn "This value is required."
  done
}

prompt_bool() {
  local label="$1"
  local default_value="$2"
  local env_name="${3:-}"
  local provided=""
  local input=""
  if [[ -n "$env_name" ]]; then
    provided="${!env_name-}"
  fi
  if [[ -z "$provided" ]]; then
    provided="$default_value"
  fi
  case "$provided" in
    true|TRUE|True|yes|YES|y|Y|1) provided="true" ;;
    false|FALSE|False|no|NO|n|N|0) provided="false" ;;
    *) provided="$default_value" ;;
  esac
  if [[ "$NON_INTERACTIVE" -eq 1 ]]; then
    REPLY="$provided"
    return 0
  fi
  if [[ "$provided" == "true" ]]; then
    printf '%s [Y/n]: ' "$label" >&2
  else
    printf '%s [y/N]: ' "$label" >&2
  fi
  IFS= read -r input
  case "$input" in
    "") REPLY="$provided" ;;
    y|Y|yes|YES|true|TRUE|True|1) REPLY="true" ;;
    n|N|no|NO|false|FALSE|False|0) REPLY="false" ;;
    *) REPLY="$provided" ;;
  esac
}

configure_harness_target() {
  case "$HARNESS" in
    opencode)
      if [[ -n "${AGENT_SETUP_OPENCODE_CONFIG:-}" ]]; then
        HARNESS_TARGET="$AGENT_SETUP_OPENCODE_CONFIG"
      elif [[ -n "${OPENCODE_MCP_CONFIG_FILE:-}" ]]; then
        HARNESS_TARGET="$OPENCODE_MCP_CONFIG_FILE"
      elif [[ -n "${OPENCODE_CONFIG_DIR:-}" ]]; then
        HARNESS_TARGET="$OPENCODE_CONFIG_DIR/mcp.json"
      elif [[ -d "$REAL_HOME/.config/nutanix-harness" ]]; then
        HARNESS_TARGET="$REAL_HOME/.config/nutanix-harness/mcp.json"
      elif [[ -d "$REAL_HOME/.config/opencode" ]]; then
        HARNESS_TARGET="${XDG_CONFIG_HOME:-$REAL_HOME/.config}/opencode/opencode.json"
      else
        HARNESS_TARGET="$REAL_HOME/.config/nutanix-harness/mcp.json"
      fi
      if [[ "$HARNESS_TARGET" == *"/opencode/opencode.json" ]]; then
        HARNESS_FORMAT="opencode-v2"
      else
        HARNESS_FORMAT="opencode"
      fi
      ;;
    cursor)
      HARNESS_TARGET="$REAL_HOME/.cursor/mcp.json"
      HARNESS_FORMAT="cursor"
      ;;
    claude)
      HARNESS_TARGET="${CLAUDE_CONFIG_DIR:-$REAL_HOME}/.claude.json"
      HARNESS_FORMAT="claude"
      ;;
  esac
}

collect_inputs() {
  local existing_pc_target=""
  local existing_name=""
  local existing_email=""
  local existing_jira_url=""
  local existing_jira_token=""
  local existing_confluence_url=""
  local existing_confluence_token=""
  local existing_sourcegraph_url=""
  local existing_sourcegraph_token=""
  local existing_gerrit_username=""
  local existing_gerrit_token=""
  local existing_pc_password=""
  local existing_v4_host=""
  local existing_v4_port=""
  local existing_v4_username=""
  local existing_v4_password=""
  local existing_v4_insecure=""
  local existing_v4_artifacts=""
  local existing_v4_logs=""
  local pc_host_from_target=""
  local pc_user_from_target=""

  existing_name="$(config_tool yaml-get "$USER_CONFIG" user.name)"
  existing_email="$(config_tool yaml-get "$USER_CONFIG" user.email)"
  existing_pc_target="$(config_tool yaml-get "$USER_CONFIG" pc.ssh_target)"
  if [[ -z "$existing_name" ]]; then
    existing_name="$(git config --global user.name 2>/dev/null || true)"
  fi
  if [[ -z "$existing_email" ]]; then
    existing_email="$(git config --global user.email 2>/dev/null || true)"
  fi
  existing_jira_url="$(config_tool yaml-get "$MCP_SECRETS" atlassian.jira_url)"
  existing_jira_token="$(config_tool yaml-get "$MCP_SECRETS" atlassian.jira_personal_token)"
  existing_confluence_url="$(config_tool yaml-get "$MCP_SECRETS" atlassian.confluence_url)"
  existing_confluence_token="$(config_tool yaml-get "$MCP_SECRETS" atlassian.confluence_personal_token)"
  existing_sourcegraph_url="$(config_tool yaml-get "$MCP_SECRETS" sourcegraph.url)"
  existing_sourcegraph_token="$(config_tool yaml-get "$MCP_SECRETS" sourcegraph.access_token)"
  existing_v4_host="$(config_tool yaml-get "$MCP_SECRETS" nutanix_v4_mcp.pc_host)"
  existing_v4_port="$(config_tool yaml-get "$MCP_SECRETS" nutanix_v4_mcp.pc_port)"
  existing_v4_username="$(config_tool yaml-get "$MCP_SECRETS" nutanix_v4_mcp.pc_username)"
  existing_v4_password="$(config_tool yaml-get "$MCP_SECRETS" nutanix_v4_mcp.pc_password)"
  existing_gerrit_username="$(config_tool gerrit-get "$GERRIT_CONFIG" username)"
  existing_gerrit_token="$(config_tool gerrit-get "$GERRIT_CONFIG" token)"

  prompt_value "Your name" "$existing_name" plain required AGENT_SETUP_USER_NAME
  USER_NAME="$REPLY"
  prompt_value "Your email" "$existing_email" plain required AGENT_SETUP_USER_EMAIL
  USER_EMAIL="$REPLY"
  prompt_value "PC SSH target (user@host)" "$existing_pc_target" plain required AGENT_SETUP_PC_SSH_TARGET
  PC_SSH_TARGET="$REPLY"
  [[ "$PC_SSH_TARGET" == *@* ]] || die "PC SSH target must be user@host"
  pc_user_from_target="${PC_SSH_TARGET%%@*}"
  pc_host_from_target="${PC_SSH_TARGET##*@}"
  PC_SSH_USER="$pc_user_from_target"
  PC_HOST="$pc_host_from_target"
  existing_pc_password="$(config_tool pc-secret-get "$PC_SECRETS" "$PC_HOST" password)"
  prompt_value "PC SSH password" "$existing_pc_password" secret required AGENT_SETUP_PC_SSH_PASSWORD
  PC_SSH_PASSWORD="$REPLY"

  if is_selected atlassian; then
    prompt_value "Jira URL" "${existing_jira_url:-$DEFAULT_JIRA_URL}" plain required AGENT_SETUP_JIRA_URL
    JIRA_URL="$REPLY"
    prompt_value "Jira personal access token" "$existing_jira_token" secret required AGENT_SETUP_JIRA_TOKEN
    JIRA_TOKEN="$REPLY"
    prompt_value "Confluence URL" "${existing_confluence_url:-$DEFAULT_CONFLUENCE_URL}" plain required AGENT_SETUP_CONFLUENCE_URL
    CONFLUENCE_URL="$REPLY"
    prompt_value "Confluence personal access token" "$existing_confluence_token" secret required AGENT_SETUP_CONFLUENCE_TOKEN
    CONFLUENCE_TOKEN="$REPLY"
  fi

  if is_selected sourcegraph; then
    prompt_value "Sourcegraph MCP URL" "${existing_sourcegraph_url:-$DEFAULT_SOURCEGRAPH_URL}" plain required AGENT_SETUP_SOURCEGRAPH_URL
    SOURCEGRAPH_URL="$REPLY"
    prompt_value "Sourcegraph access token" "$existing_sourcegraph_token" secret required AGENT_SETUP_SOURCEGRAPH_TOKEN
    SOURCEGRAPH_TOKEN="$REPLY"
  fi

  if is_selected gerrit; then
    prompt_value "nugerrit username" "$existing_gerrit_username" plain required AGENT_SETUP_GERRIT_USERNAME
    GERRIT_USERNAME="$REPLY"
    prompt_value "nugerrit HTTP password" "$existing_gerrit_token" secret required AGENT_SETUP_GERRIT_TOKEN
    GERRIT_TOKEN="$REPLY"
    GERRIT_BASE_URL="$DEFAULT_GERRIT_URL"
  fi

  if is_selected nutanix-v4; then
    existing_v4_artifacts="$(config_tool harness-env-get "$HARNESS_TARGET" "$HARNESS_FORMAT" nutanix-v4-mcp ARTIFACTS_DIR)"
    existing_v4_logs="$(config_tool harness-env-get "$HARNESS_TARGET" "$HARNESS_FORMAT" nutanix-v4-mcp LOG_DIR)"
    existing_v4_insecure="$(config_tool harness-env-get "$HARNESS_TARGET" "$HARNESS_FORMAT" nutanix-v4-mcp PC_INSECURE)"
    prompt_value "Nutanix v4 PC host" "${existing_v4_host:-$PC_HOST}" plain required AGENT_SETUP_V4_HOST
    V4_HOST="$REPLY"
    prompt_value "Nutanix v4 PC port" "${existing_v4_port:-9440}" plain required AGENT_SETUP_V4_PORT
    V4_PORT="$REPLY"
    prompt_value "Nutanix v4 PC username" "${existing_v4_username:-admin}" plain required AGENT_SETUP_V4_USERNAME
    V4_USERNAME="$REPLY"
    prompt_value "Nutanix v4 PC password" "$existing_v4_password" secret required AGENT_SETUP_V4_PASSWORD
    V4_PASSWORD="$REPLY"
    prompt_bool "Disable Nutanix v4 TLS verification (lab/self-signed only)?" "${existing_v4_insecure:-false}" AGENT_SETUP_V4_INSECURE
    V4_INSECURE="$REPLY"
    V4_ARTIFACTS="${existing_v4_artifacts:-$V4_DIR/artifacts}"
    V4_LOGS="${existing_v4_logs:-$V4_DIR/logs}"
  fi
}

verify_main_repo() {
  if [[ -d "$MAIN_DIR/.git" ]]; then
    info "Main repo present: $MAIN_DIR"
    return 0
  fi
  if [[ "$SKIP_INSTALL" -eq 1 ]]; then
    warn "Main repo not found at $MAIN_DIR; continuing because --skip-install was used."
    return 0
  fi
  die "Main repo not found at $MAIN_DIR. Clone the single main repo first; setup will not clone it."
}

discover_repos() {
  info "Discovering local repository checkouts"
  backup_file "$REPO_MAP" repo-map
  REPO_SCAN_ROOTS="${AGENT_SETUP_REPO_SCAN_ROOTS:-}" MAIN_DIR="$MAIN_DIR" \
    REPO_SCAN_DRY_RUN="$DRY_RUN" \
    config_tool repo-discover "$PROJECT_MAP" "$REPO_MAP" "$REAL_HOME"
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || die "Required command not found: $1"
}

find_python311() {
  local candidate=""
  local path=""
  for candidate in python3.13 python3.12 python3.11 python3; do
    path="$(command -v "$candidate" 2>/dev/null || true)"
    [[ -n "$path" ]] || continue
    if "$path" -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 11) else 1)' >/dev/null 2>&1; then
      PYTHON311="$path"
      PYTHON311_MINOR="$("$path" -c 'import sys; print(sys.version_info[1])')"
      return 0
    fi
  done
  return 1
}

check_prerequisites() {
  require_command git
  require_command curl
  require_command python3
  if is_selected atlassian && [[ "$SKIP_INSTALL" -eq 0 ]]; then
    require_command docker
    docker info >/dev/null 2>&1 || die "Docker is installed but the daemon is not available to this user."
  fi
  if [[ "$SKIP_INSTALL" -eq 0 ]] && { is_selected gerrit || is_selected nutanix-v4; }; then
    find_python311 || die "Python 3.11 or newer is required for the selected MCP servers."
    info "Using Python for MCP environments: $PYTHON311"
  fi
}

ensure_repo() {
  local name="$1"
  local url="$2"
  local mirror="$3"
  local directory="$4"
  if [[ -d "$directory/.git" ]]; then
    if [[ -n "$(git -C "$directory" status --porcelain 2>/dev/null || true)" ]]; then
      warn "$name checkout is dirty; leaving its source and branch unchanged."
    elif [[ "$SKIP_INSTALL" -eq 0 ]]; then
      info "Updating clean $name checkout"
      run_cmd git -C "$directory" pull --ff-only
    fi
    return 0
  fi
  if [[ -e "$directory" ]]; then
    die "$name path exists but is not a Git checkout: $directory"
  fi
  if [[ "$SKIP_INSTALL" -eq 1 ]]; then
    warn "$name checkout is missing at $directory; skipping because --skip-install was used."
    return 0
  fi
  info "Cloning $name"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] git clone %q %q\n' "$url" "$directory"
    return 0
  fi
  mkdir -p "$(dirname -- "$directory")"
  if ! git clone "$url" "$directory"; then
    [[ -n "$mirror" ]] || die "Failed to clone $name"
    warn "Primary $name clone failed; trying the mirror."
    git clone "$mirror" "$directory"
  fi
}

ensure_python_env() {
  local directory="$1"
  local python_path="$directory/.venv/bin/python"
  if [[ ! -x "$python_path" ]]; then
    info "Creating virtual environment in $directory"
    run_cmd "$PYTHON311" -m venv "$directory/.venv"
  fi
  if ! "$python_path" -m pip --version >/dev/null 2>&1; then
    run_cmd "$python_path" -m ensurepip --upgrade
  fi
}

install_gerrit() {
  is_selected gerrit || return 0
  ensure_repo gerrit "https://gerrit.googlesource.com/gerrit-mcp-server" "https://github.com/GerritCodeReview/gerrit-mcp-server" "$GERRIT_DIR"
  if [[ "$SKIP_INSTALL" -eq 1 ]]; then
    return 0
  fi
  if [[ "$PYTHON311_MINOR" -lt 12 ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
      printf '[dry-run] patch Gerrit Python 3.11 compatibility in %s\n' "$GERRIT_DIR"
    else
      config_tool gerrit-patch "$GERRIT_DIR"
    fi
  fi
  ensure_python_env "$GERRIT_DIR"
  if [[ "$DRY_RUN" -eq 0 ]] && ! PYTHONPATH="$GERRIT_DIR" "$GERRIT_DIR/.venv/bin/python" -c 'import gerrit_mcp_server.main' >/dev/null 2>&1; then
    info "Installing Gerrit MCP Python package"
    run_cmd "$GERRIT_DIR/.venv/bin/python" -m pip install --disable-pip-version-check --index-url https://pypi.org/simple -e "$GERRIT_DIR"
  fi
  if [[ "$DRY_RUN" -eq 0 && "$SKIP_VERIFY" -eq 0 ]]; then
    PYTHONPATH="$GERRIT_DIR" "$GERRIT_DIR/.venv/bin/python" -m py_compile "$GERRIT_DIR/gerrit_mcp_server/main.py"
  fi
}

install_v4() {
  is_selected nutanix-v4 || return 0
  ensure_repo nutanix-v4 "https://github.com/nutanix/ntnx-api-mcp-server" "" "$V4_DIR"
  if [[ "$SKIP_INSTALL" -eq 1 ]]; then
    return 0
  fi
  ensure_python_env "$V4_DIR"
  if [[ "$DRY_RUN" -eq 0 ]] && ! PYTHONPATH="$V4_DIR" "$V4_DIR/.venv/bin/python" -c 'import src.cli' >/dev/null 2>&1; then
    info "Installing Nutanix v4 MCP Python package"
    run_cmd "$V4_DIR/.venv/bin/python" -m pip install --disable-pip-version-check --index-url https://pypi.org/simple -e "$V4_DIR"
  fi
  local has_artifacts=0
  local candidate=""
  for candidate in "$V4_ARTIFACTS"/*.yaml "$V4_ARTIFACTS"/*.yml; do
    if [[ -f "$candidate" ]]; then
      has_artifacts=1
      break
    fi
  done
  if [[ "$has_artifacts" -eq 0 ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
      printf '[dry-run] download Nutanix v4 artifacts into %s\n' "$V4_ARTIFACTS"
    else
      info "Downloading Nutanix v4 API artifacts"
      mkdir -p "$V4_ARTIFACTS" "$V4_LOGS" "$SCRATCH_DIR"
      local temp_dir
      temp_dir="$(mktemp -d "$SCRATCH_DIR/v4-init.XXXXXX")"
      if ! (
        cd "$temp_dir" && env \
          PC_HOST="$V4_HOST" \
          PC_PORT="$V4_PORT" \
          PC_USERNAME="$V4_USERNAME" \
          PC_PASSWORD="$V4_PASSWORD" \
          PC_INSECURE="$V4_INSECURE" \
          ARTIFACTS_DIR="$V4_ARTIFACTS" \
          LOG_DIR="$V4_LOGS" \
          "$V4_DIR/.venv/bin/nutanix-mcp" init
      ); then
        rm -rf "$temp_dir"
        die "Nutanix v4 artifact initialization failed."
      fi
      rm -rf "$temp_dir"
    fi
  else
    info "Nutanix v4 artifacts already present: $V4_ARTIFACTS"
  fi
}

install_atlassian() {
  is_selected atlassian || return 0
  if [[ "$SKIP_INSTALL" -eq 1 ]]; then
    return 0
  fi
  info "Pulling Atlassian MCP image"
  run_cmd docker pull "$ATLASS_IMAGE"
}

write_configs() {
  info "Writing local configuration and MCP credentials"
  if [[ "$DRY_RUN" -eq 0 ]]; then
    mkdir -p "$CONFIG_DIR" "$RUNTIME_DIR"
  fi
  backup_file "$USER_CONFIG" user
  backup_file "$PC_SECRETS" pc-secrets
  backup_file "$MCP_SECRETS" mcp-secrets
  if [[ "$DRY_RUN" -eq 0 ]]; then
    USER_NAME="$USER_NAME" USER_EMAIL="$USER_EMAIL" PC_SSH_TARGET="$PC_SSH_TARGET" \
      config_tool user-write "$USER_CONFIG"
    PC_HOST="$PC_HOST" PC_SSH_USER="$PC_SSH_USER" PC_SSH_PASSWORD="$PC_SSH_PASSWORD" \
      PC_NAME="default-lab-pc" PC_NOTES="Default lab PC for repro/patch" \
      config_tool pc-secret-upsert "$PC_SECRETS"
    SELECTED_MCPS="$SELECTED_MCPS" JIRA_URL="${JIRA_URL:-}" JIRA_TOKEN="${JIRA_TOKEN:-}" \
      CONFLUENCE_URL="${CONFLUENCE_URL:-}" CONFLUENCE_TOKEN="${CONFLUENCE_TOKEN:-}" \
      SOURCEGRAPH_URL="${SOURCEGRAPH_URL:-}" SOURCEGRAPH_TOKEN="${SOURCEGRAPH_TOKEN:-}" \
      PC_SSH_TARGET="$PC_SSH_TARGET" V4_HOST="${V4_HOST:-}" V4_PORT="${V4_PORT:-9440}" \
      V4_USERNAME="${V4_USERNAME:-}" V4_PASSWORD="${V4_PASSWORD:-}" \
      GERRIT_CONFIG="$GERRIT_CONFIG" \
      config_tool mcp-secrets-write "$MCP_SECRETS"
    if is_selected gerrit; then
      mkdir -p "$GERRIT_DIR"
      GERRIT_BASE_URL="$GERRIT_BASE_URL" GERRIT_USERNAME="$GERRIT_USERNAME" GERRIT_TOKEN="$GERRIT_TOKEN" \
        config_tool gerrit-write "$GERRIT_CONFIG"
      chmod 600 "$GERRIT_CONFIG" 2>/dev/null || true
    fi
  else
    printf '[dry-run] write %s, %s, %s\n' "$USER_CONFIG" "$PC_SECRETS" "$MCP_SECRETS"
    if is_selected gerrit; then
      printf '[dry-run] write %s\n' "$GERRIT_CONFIG"
    fi
  fi
  if [[ "$DRY_RUN" -eq 0 ]]; then
    chmod 600 "$USER_CONFIG" "$PC_SECRETS" "$MCP_SECRETS" 2>/dev/null || true
  fi
}

write_harness_config() {
  info "Configuring harness: $HARNESS ($HARNESS_TARGET)"
  backup_file "$HARNESS_TARGET" "harness-$HARNESS"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] merge selected MCP servers into %s\n' "$HARNESS_TARGET"
    return 0
  fi
  mkdir -p "$(dirname -- "$HARNESS_TARGET")"
  local gerrit_python="$GERRIT_DIR/.venv/bin/python"
  local gerrit_main="$GERRIT_DIR/gerrit_mcp_server/main.py"
  SELECTED_MCPS="$SELECTED_MCPS" \
    JIRA_URL="${JIRA_URL:-}" JIRA_TOKEN="${JIRA_TOKEN:-}" \
    CONFLUENCE_URL="${CONFLUENCE_URL:-}" CONFLUENCE_TOKEN="${CONFLUENCE_TOKEN:-}" \
    SOURCEGRAPH_URL="${SOURCEGRAPH_URL:-}" SOURCEGRAPH_TOKEN="${SOURCEGRAPH_TOKEN:-}" \
    GERRIT_DIR="$GERRIT_DIR" GERRIT_CONFIG="$GERRIT_CONFIG" \
    GERRIT_PYTHON="$gerrit_python" GERRIT_MAIN="$gerrit_main" \
    V4_HOST="${V4_HOST:-}" V4_PORT="${V4_PORT:-9440}" V4_INSECURE="${V4_INSECURE:-false}" \
    V4_ARTIFACTS="${V4_ARTIFACTS:-$V4_DIR/artifacts}" V4_LOGS="${V4_LOGS:-$V4_DIR/logs}" \
    V4_USERNAME="${V4_USERNAME:-}" V4_PASSWORD="${V4_PASSWORD:-}" \
    V4_BINARY="$V4_DIR/.venv/bin/nutanix-mcp" ATLASS_IMAGE="$ATLASS_IMAGE" \
    config_tool harness-merge "$HARNESS_TARGET" "$HARNESS_FORMAT"
  chmod 600 "$HARNESS_TARGET" 2>/dev/null || true
}

verify_installation() {
  if [[ "$SKIP_VERIFY" -eq 1 || "$DRY_RUN" -eq 1 ]]; then
    return 0
  fi
  info "Verifying installation"
  if is_selected gerrit; then
    GERRIT_BASE_URL="$GERRIT_BASE_URL" GERRIT_USERNAME="$GERRIT_USERNAME" GERRIT_TOKEN="$GERRIT_TOKEN" \
      config_tool verify-gerrit
  fi
  if is_selected sourcegraph; then
    SOURCEGRAPH_URL="$SOURCEGRAPH_URL" SOURCEGRAPH_TOKEN="$SOURCEGRAPH_TOKEN" \
      config_tool verify-sourcegraph
  fi
  if is_selected atlassian; then
    docker image inspect "$ATLASS_IMAGE" >/dev/null 2>&1 || die "Atlassian MCP image is not available locally."
  fi
  if is_selected nutanix-v4; then
    [[ -x "$V4_DIR/.venv/bin/nutanix-mcp" ]] || die "Nutanix v4 MCP executable is missing."
    mkdir -p "$SCRATCH_DIR" "$V4_LOGS"
    local temp_dir
    temp_dir="$(mktemp -d "$SCRATCH_DIR/v4-verify.XXXXXX")"
    if ! (
      cd "$temp_dir" && env \
        PC_HOST="$V4_HOST" \
        PC_PORT="$V4_PORT" \
        PC_USERNAME="$V4_USERNAME" \
        PC_PASSWORD="$V4_PASSWORD" \
        PC_INSECURE="$V4_INSECURE" \
        ARTIFACTS_DIR="$V4_ARTIFACTS" \
        LOG_DIR="$V4_LOGS" \
        "$V4_DIR/.venv/bin/nutanix-mcp" run --validate-only >/dev/null
    ); then
      rm -rf "$temp_dir"
      die "Nutanix v4 MCP validation failed. Use --skip-verify to configure without validation."
    fi
    rm -rf "$temp_dir"
  fi
  info "Verification complete"
}

print_summary() {
  cat <<EOF

Setup summary:
  Harness: $HARNESS
  Harness config: $HARNESS_TARGET
  MCPs: ${SELECTED_MCPS:-none}
  User config: $USER_CONFIG
  MCP secrets: $MCP_SECRETS
  PC secrets: $PC_SECRETS
  Repo map: $REPO_MAP
  Main repo: $MAIN_DIR
EOF
  if [[ -d "$BACKUP_DIR" ]]; then
    printf '  Backups: %s\n' "$BACKUP_DIR"
  fi
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '\nDry run only; no files were changed.\n'
  else
    printf '\nRestart or reload the harness to pick up the MCP configuration.\n'
  fi
}

main() {
  parse_args "$@"
  resolve_home
  detect_harness
  configure_harness_target
  select_mcps
  verify_main_repo
  discover_repos
  check_prerequisites
  collect_inputs
  install_gerrit
  install_v4
  install_atlassian
  write_configs
  write_harness_config
  verify_installation
  print_summary
}

main "$@"