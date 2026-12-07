# Presidential Apparatus backend

PA collects evidence hourly and runs long-only stock research in response to a Base44 admin request. n8n schedules the work, PostgreSQL records state and provenance, the PA service executes validated tasks, and OpenMediaVault stores immutable run artifacts. Base44 communicates through an outbound bridge from the cluster.

## Install and verify

- [Project walkthrough and first run](docs/first-run.md)
- [Installation, k3s verification, and rollback](docs/runbook.md)
- [Linux, Tailscale, k3s, and OMV hardening](docs/security-hardening.md)
- [Operational status and recovery](docs/operations.md)
- [Base44 patch and outbound contract](docs/base44-patch.md)
- [n8n exports, credential binding, and publishing](n8n/README.md)
- [Behavior specification and workflow graph](specs/behavior.md)
- [Internal OpenAPI](specs/openapi.json), [model response schemas](specs/model.schema.json), and [adapter schemas](specs/adapters.schema.json)

Build from the workspace root, which contains this package and `02_AI_PROMPTS`. The release archive includes the five reference prompts and both historical SQL baselines for the compatibility tests. Live installs use the actual owner image digest, approved source registry and prompts, approved strategy, and existing OHLCV interface. See [release verification](docs/release-verification.md) for which gates were exercised.

## Tests

From `pa-backend`, install `requirements.txt` and `pytest==8.4.2` into an isolated Python 3.12 environment, then run `python -m pytest`. For database tests, set `PA_TEST_POSTGRES_DSN` to a disposable PostgreSQL instance with `CREATE DATABASE` and `PA_TEST_PSQL` to the path of its compatible `psql` executable. Set `PA_ENGINE_TEST_ADMIN_DSN` to the same disposable server to also exercise the authenticated HTTP API, bridge, research stages, archive, and delivery reconciliation with synthetic inputs. The integration suites create and remove their own fixture databases.

Live source handlers cover approved RSS/Atom, configured HTTPS JSON feeds, and public Firefox pages with stable item identities. The source registry supplies the endpoint, parser mapping, and credential references. The owner runbook covers verification for feeds that require app-specific integrations.
