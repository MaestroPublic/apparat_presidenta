# PA backend 0.1.0 release verification

| Check | Result |
|---|---|
| Python and PostgreSQL | 38 tests passed on Python 3.12.10 with the package's pinned dependencies and disposable PostgreSQL 18.7. `pip check` found no broken requirements. Tests cover fresh install, migration through version 002, both supplied SQL baselines, and drift rejection. Legacy public tables are retained. The active `pa` schema starts its own collection history. |
| Research fixture | Exercised the authenticated API and synthetic Base44 bridge, degraded participation, pre-close score redispatch, technical calculations, closed-run mirroring, checksummed archive writes, and ambiguous Rocket.Chat acknowledgement recovery. The loopback smoke tool resumed the same run after restarting Uvicorn, then completed a second run with insufficient reports. Fixtures used independent secrets and endpoints. |
| Operator recovery | Verified that terminal archive and Base44 jobs can be repaired, a delivery receipt can be reconciled without another send, and a stuck run can be fenced and archived. Repairs preserved the committed artifacts and updated the final run mirror. |
| n8n workflow compatibility | Imported and re-exported all seven workflows on n8n 2.49.7 using a disposable PostgreSQL database. Verified actual workflow and credential IDs, connections, service origin, and dispatcher links. Executed Collection through the shared dispatcher and authenticated HTTP node against a synthetic loopback stub with the standalone CLI. |
| Deployment resources | Rendered both k3s overlays with kubectl 1.36.0, including the release-specific owner migration Job. The overlays preserve the owner services and target a private backend with a separately provisioned OMV archive. |
| Owner deployment | Container build and push, k3s queue-mode execution, server dry-run, cross-node OMV restore, and live external smoke tests remain owner-environment checks. The deployed n8n version and real OHLCV interface remain unverified. |

Production activation needs the owner Base44 patch and approved configuration, a representative OHLCV sample, reachable local model endpoints, approved source mappings, and provisioned storage. Live setup publication and feedback each have a separate configuration gate. Source types that need a provider-specific method or authentication flow must be connected through an approved normalized feed or a provider adapter before they count as covered.

Run the package checks with `python -m pytest` from `pa-backend`. See [the README](../README.md) for the disposable database environment variables and [the runbook](runbook.md) for staging, restore, and cutover commands.
