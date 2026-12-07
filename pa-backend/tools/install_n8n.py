"""Import the PA workflows into a chosen n8n project without publishing them."""

import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path
from urllib.parse import urlsplit


WORKFLOWS = Path(__file__).resolve().parents[1] / "n8n" / "workflows"
DISPATCH = "dispatch"
TICKS = ("collection", "enrichment", "research", "bridge", "publication", "feedback")

# Limit what leaves the n8n main pod. An encrypted credential export contains
# more data than the installer needs and is removed before this command exits.
EXPORT = r"""
set -eu
umask 077
d=$(mktemp -d)
trap 'rm -f "$d/export.json" "$d/cli.log"; rmdir "$d"' EXIT
if [ "$1" = credentials ]; then
    n8n export:credentials --projectId="$2" --output="$d/export.json" >&2
else
    if ! N8N_LOG_LEVEL=debug n8n export:workflow --all --output="$d/export.json" >"$d/cli.log" 2>&1; then
        grep -qF 'No workflows found with specified filters' "$d/cli.log" || exit 1
        printf '[]\n'
        exit 0
    fi
fi
if [ ! -s "$d/export.json" ]; then
    [ "$1" = workflow ] && grep -qF 'No workflows found with specified filters' "$d/cli.log" || exit 1
    printf '[]\n'
    exit 0
fi
node -e '
const rows = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
const included = new Set(JSON.parse(process.argv[3]));
const projected = (Array.isArray(rows) ? rows : [rows]).map(x =>
  process.argv[2] === "credentials" ? {id:x.id, name:x.name, type:x.type} :
  {id:x.id, name:x.name, active:x.active, activeVersionId:x.activeVersionId,
   ...(included.has(x.id) ? {nodes:x.nodes, connections:x.connections} : {})});
process.stdout.write(JSON.stringify(projected));
' "$d/export.json" "$1" "$3"
"""

IMPORT = r"""
set -eu
umask 077
d=$(mktemp -d)
trap 'rm -f "$d/import.json"; rmdir "$d"' EXIT
cat > "$d/import.json"
n8n import:workflow --projectId="$1" --input="$d/import.json"
"""


def workflow_id(installation, kind):
    return hashlib.sha256(f"pa/workflow/1/{installation}/{kind}".encode()).hexdigest()[:16]


def render(installation, service_origin, credential):
    if not re.fullmatch(r"[A-Za-z0-9._-]{1,60}", installation):
        raise ValueError("Installation key must contain 1–60 letters, digits, dots, '_' or '-'")
    url = urlsplit(service_origin)
    if (
        url.scheme not in {"http", "https"}
        or not url.hostname
        or url.username
        or url.password
        or url.path not in {"", "/"}
        or url.query
        or url.fragment
        or not re.fullmatch(r"[A-Za-z0-9.-]+(?::[0-9]+)?", url.netloc)
    ):
        raise ValueError("Service origin must be an internal HTTP(S) origin without a path")
    origin = service_origin.rstrip("/")
    bound = {}
    for kind in (DISPATCH, *TICKS):
        flow = json.loads((WORKFLOWS / f"{kind}.json").read_text(encoding="utf-8"))
        flow["id"] = workflow_id(installation, kind)
        flow["name"] += f" [{installation}]"
        if flow["active"] or any("webhook" in node["type"].lower() for node in flow["nodes"]):
            raise ValueError("A PA workflow must ship unpublished and without a webhook")
        for node in flow["nodes"]:
            if node["type"] == "n8n-nodes-base.httpRequest":
                node["parameters"]["url"] = node["parameters"]["url"].replace(
                    "PA_SERVICE_ORIGIN", origin
                )
                node["credentials"]["httpHeaderAuth"] = {
                    "id": credential["id"], "name": credential["name"]
                }
            elif node["type"] == "n8n-nodes-base.executeWorkflow":
                node["parameters"]["workflowId"]["value"] = workflow_id(installation, DISPATCH)
        bound[kind] = flow
    return bound


class N8n:
    def __init__(self, namespace, workload, container, context=None):
        kube_context = ["--context", context] if context else []
        self.command = ["kubectl", *kube_context, "-n", namespace, "exec"]
        self.target = [workload, "-c", container, "--"]

    def run(self, arguments, *, payload=None):
        stdin = ["-i"] if payload is not None else []
        return subprocess.run(
            [*self.command, *stdin, *self.target, *arguments],
            input=payload, capture_output=True, text=True, encoding="utf-8", check=True,
        ).stdout.strip()

    def export(self, resource, project_id, include=()):
        return json.loads(self.run(
            ["sh", "-c", EXPORT, "pa-export", resource, project_id, json.dumps(include)]
        ))

    def load(self, workflows, project_id):
        self.run(["sh", "-c", IMPORT, "pa-import", project_id], payload=json.dumps(workflows))


def check_existing(saved, desired):
    pairs = {(item["id"], item["name"]) for item in desired.values()}
    ids = {key for key, _ in pairs}
    names = {name for _, name in pairs}
    for row in saved:
        if row["id"] in ids or row["name"] in names:
            if (row["id"], row["name"]) not in pairs:
                raise ValueError(f"Workflow name or ID collision for {row['id']}")
            if row.get("active") or row.get("activeVersionId"):
                raise ValueError(f"Unpublish PA workflow {row['id']} before import")


def verify_import(saved, desired):
    actual_ids = {row["id"]: row for row in saved}
    check_existing(saved, desired)
    for flow in desired.values():
        if flow["id"] not in actual_ids:
            raise ValueError(f"n8n did not retain assigned workflow ID {flow['id']}")
        actual = actual_ids[flow["id"]]
        expected_nodes = {node["name"]: node for node in flow["nodes"]}
        if set(expected_nodes) != {node["name"] for node in actual["nodes"]}:
            raise ValueError(f"Node names differ for imported workflow {flow['id']}")
        if actual["connections"] != flow["connections"]:
            raise ValueError(f"Connections differ for imported workflow {flow['id']}")
        for node in actual["nodes"]:
            expected = expected_nodes[node["name"]]
            if node["type"] != expected["type"] or node["typeVersion"] != expected["typeVersion"]:
                raise ValueError(f"Node compatibility mismatch for {node['name']}")
            if node["type"] == "n8n-nodes-base.executeWorkflow":
                target = node["parameters"]["workflowId"]["value"]
                if target != expected["parameters"]["workflowId"]["value"] or target not in actual_ids:
                    raise ValueError(f"Unresolved dispatcher workflow from {flow['id']}")
            if node["type"] == "n8n-nodes-base.httpRequest":
                if node.get("credentials") != expected.get("credentials"):
                    raise ValueError(f"Credential not retained in workflow {flow['id']}")
                if node["parameters"]["url"] != expected["parameters"]["url"]:
                    raise ValueError(f"Service origin not retained in workflow {flow['id']}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=["import", "verify"])
    parser.add_argument("--namespace", required=True, help="n8n namespace")
    parser.add_argument("--context", help="Kubernetes context for every kubectl command")
    parser.add_argument("--workload", default="deployment/n8n-main")
    parser.add_argument("--container", default="n8n-main")
    parser.add_argument("--project-id", required=True, help="Target n8n project containing the credential")
    parser.add_argument("--credential-id", required=True, help="Existing n8n HTTP Header Auth credential ID")
    parser.add_argument("--installation", required=True, help="Stable name unique to this n8n project/environment")
    parser.add_argument("--service-origin", required=True)
    parser.add_argument("--expected-n8n-version", required=True, help="Pin to the exact version verified for this installation")
    args = parser.parse_args()
    n8n = N8n(args.namespace, args.workload, args.container, args.context)
    try:
        version = n8n.run(["n8n", "--version"]).splitlines()[-1]
        if version != args.expected_n8n_version:
            raise ValueError(f"n8n version {version} differs from requested {args.expected_n8n_version}")
        credentials = n8n.export("credentials", args.project_id)
        credential = next((row for row in credentials if row["id"] == args.credential_id), None)
        if not credential or credential.get("type") != "httpHeaderAuth":
            raise ValueError("HTTP Header Auth credential not found in the target n8n project")
        desired = render(args.installation, args.service_origin, credential)
        included = [flow["id"] for flow in desired.values()]
        if args.operation == "import":
            check_existing(n8n.export("workflow", args.project_id), desired)
            n8n.load(list(desired.values()), args.project_id)
        verify_import(n8n.export("workflow", args.project_id, included), desired)
    except subprocess.CalledProcessError as exc:
        parser.exit(
            1,
            f"n8n command failed with status {exc.returncode}. Confirm kubectl access, "
            "n8n CLI version, project, and credential in the target pod.\n",
        )
    except (ValueError, KeyError, IndexError, OSError) as exc:
        parser.exit(1, f"Unable to verify n8n installation: {exc}\n")
    print(json.dumps({key: item["id"] for key, item in desired.items()}, indent=2))


if __name__ == "__main__":
    main()
