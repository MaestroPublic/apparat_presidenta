"""Generate secret manifests for a new disposable pa-fixture namespace."""

import json
from secrets import token_urlsafe


def secret(name, values):
    return {
        "apiVersion": "v1",
        "kind": "Secret",
        "metadata": {"name": name, "namespace": "pa-fixture"},
        "type": "Opaque",
        "stringData": values,
    }


def make_secrets():
    owner_password = token_urlsafe(32)
    runtime_password = token_urlsafe(32)
    n8n_password = token_urlsafe(32)
    addr = "fixture-postgres.pa-fixture.svc.cluster.local:5432/pa_fixture"
    return {
        "apiVersion": "v1",
        "kind": "List",
        "items": [
            secret("fixture-postgres", {
                "POSTGRES_PASSWORD": owner_password,
                "PA_RUNTIME_PASSWORD": runtime_password,
                "DB_POSTGRESDB_PASSWORD": n8n_password,
            }),
            secret("pa-runtime", {
                "PA_API_TOKEN": token_urlsafe(32),
                "PA_DATABASE_URL": f"postgresql://pa_fixture_runtime:{runtime_password}@{addr}",
            }),
            secret("pa-migration", {
                "PA_MIGRATION_DATABASE_URL": f"postgresql://pa_fixture_owner:{owner_password}@{addr}",
                "PA_DB_RUNTIME_ROLE": "pa_fixture_runtime",
            }),
            secret("fixture-n8n", {
                "DB_POSTGRESDB_PASSWORD": n8n_password,
                "N8N_ENCRYPTION_KEY": token_urlsafe(48),
            }),
        ],
    }


if __name__ == "__main__":
    print(json.dumps(make_secrets()))
