# Installation, verification, and recovery

The deployment examples use Bash on the Linux admin or build host. Run them from the workspace root unless indicated. Use a disposable k3s context for fixture testing and a separately recorded owner context for rollout. All service endpoints are private ClusterIP services. The fixture n8n editor is available through a loopback port-forward. See the [first-run walkthrough](first-run.md) for the Windows source check and an explicit-context fixture walkthrough.

## Build and record runtime versions

Build with the reference bundle at the workspace root. The image includes the current Markdown prompts, Python service, migration assets, and fixture configuration. Tag the result in a registry available to the target k3s nodes and capture its immutable digest. Set the target overlay's `images` entry to the registry image and digest. The example registry reference must be replaced before applying either overlay.

```sh
docker build -f pa-backend/Dockerfile -t "$PA_BUILT_IMAGE" .
docker push "$PA_BUILT_IMAGE"
docker inspect "$PA_BUILT_IMAGE" --format '{{json .RepoDigests}}'
python -m pip install -r pa-backend/requirements.txt pytest==8.4.2
(cd pa-backend && python -m pytest)
```

In each release overlay, keep the image lookup name `pa-backend`, replace the example `newName` with the image repository, and replace `newTag` with `digest: sha256:<published-digest>`. Add the owner's registry pull Secret to the pod template if the registry is private. Render with `kubectl kustomize <overlay-path>` before the server dry-run.

Check the n8n main and worker binaries with `n8n --version`. The disposable overlay pins 2.49.7 and enables queue mode with a separate n8n database, Redis, and one shared encryption key. Match the checked owner versions before importing into the owner instance. Test n8n node versions and the worker queue on a disposable instance of the owner version if it differs. [n8n queue mode](https://docs.n8n.io/deploy/host-n8n/configure-n8n/scaling/enable-queue-mode.md) · [n8n server CLI](https://docs.n8n.io/deploy/host-n8n/configure-n8n/use-the-command-line.md)

The 2.49.7 CLI imported and re-exported all seven workflows inactive against disposable PostgreSQL 18.7. A standalone `n8n execute` also ran Collection through the dispatcher and received `processed: 1` from an authenticated loopback stub. That test briefly published only the dispatcher with `N8N_USE_WORKFLOW_PUBLICATION_SERVICE=false` because the editor main was stopped. Keep the default publication service for the k3s fixture and verify the dispatcher is published on its running main before enabling schedules. The queue-mode worker check remains a separate rollout gate.

## Isolated fixture deployment

Use the copy of `pa-backend/k3s/fixture` with the verified PA image reference. Check that the k3s context has `local-path` storage and CoreDNS pods with the `k8s-app=kube-dns` label. The fixture namespaces, database roles, queue, and archive are separate from the owner services. The fixture's network policy restricts application traffic to its own services and cluster DNS. No Base44, provider, or Rocket.Chat credentials belong in this environment.

```sh
kubectl config current-context
export PA_FIXTURE_CONTEXT='YOUR_FIXTURE_CONTEXT'
k() { kubectl --context "$PA_FIXTURE_CONTEXT" "$@"; }
set -o pipefail
k get storageclass local-path
k apply -f pa-backend/k3s/fixture/namespace.yaml
python pa-backend/tools/fixture_secrets.py | k create -f -
k apply --dry-run=server -k pa-backend/k3s/fixture
k apply -k pa-backend/k3s/fixture
k -n pa-fixture wait --for=condition=complete job/pa-migrate-v1 --timeout=300s
k -n pa-fixture rollout status deployment/pa-backend --timeout=300s
k -n pa-fixture rollout status deployment/n8n-main --timeout=300s
k -n pa-fixture rollout status deployment/n8n-worker --timeout=300s
k -n pa-fixture port-forward svc/n8n-main 5678:5678 --address=127.0.0.1
```

Generate fixture secrets once per fresh fixture database. Keep that Secret set with its persisted data. Set up the fixture n8n owner in the loopback editor. Create a project credential of type **HTTP Header Auth**, with name field `Authorization` and value `Bearer <fixture PA_API_TOKEN>`. Obtain that token from the fixture Secret through your local secret-management workflow. Find the project and credential IDs in the editor. Use the production credential separately with its own installation name.

Run the importer from the workspace root. Use the same command with `verify` in place of `import` before publishing. The output contains the actual seven workflow IDs needed for rollback and publication.

```sh
python pa-backend/tools/install_n8n.py import \
  --context "$PA_FIXTURE_CONTEXT" \
  --namespace pa-fixture \
  --project-id "$PA_FIXTURE_PROJECT_ID" \
  --credential-id "$PA_FIXTURE_CREDENTIAL_ID" \
  --installation fixture \
  --expected-n8n-version 2.49.7 \
  --service-origin http://pa-backend.pa-fixture.svc.cluster.local:8000
```

Keep the fixture schedules unpublished for the direct backend smoke test. Set the same `PA_FIXTURE_CONTEXT` in each terminal. Port-forward the PA service from a second terminal and supply `PA_FIXTURE_TOKEN` to the smoke process through your local secret workflow. Its value is the fixture Secret's `PA_API_TOKEN` without the `Bearer ` prefix.

```sh
kubectl --context "$PA_FIXTURE_CONTEXT" -n pa-fixture port-forward svc/pa-backend 18000:8000 --address=127.0.0.1
```

```sh
PA_FIXTURE_TOKEN="$(kubectl --context "$PA_FIXTURE_CONTEXT" -n pa-fixture get secret pa-runtime -o jsonpath='{.data.PA_API_TOKEN}' | base64 --decode)" \
  python pa-backend/tools/smoke_fixture.py
```

The smoke tool requires an authenticated identity of `TEST` with fixture adapters before sending a tick. On a freshly populated fixture it verifies accepted intake, repeated request idempotency, competing request rejection, selected research, synthetic delivery, and archive persistence. Use `--start-only` followed by `--resume` to leave an accepted run in PostgreSQL and finish the same run after restarting the fixture service. A subsequent run after consuming all synthetic evidence can verify the coverage guard with `--expect INSUFFICIENT_REPORTS`. The no-actionable-signal market-data case is covered by the backend integration test.

Check the queue path separately. Use a manual **Collection** execution in the n8n editor and confirm the worker processed the HTTP call. For a scheduled check publish the **Tick dispatcher** before any caller. Inspect the artifacts under `/var/lib/pa/archive` in the fixture PA pod and exercise **Delayed feedback** against due fixture data.

Check recovery by interrupting the fixture worker while it has a leased task, restarting it, and observing completion after the lease expires. Verify that the late completion cannot replace a newer attempt. Check queue execution on the worker, n8n main and worker versions, and the artifact and receipt history. Run the database acceptance tests against a disposable Postgres database as documented in the test suite. Merely rendering JSON proves the bindings compile, while a queue execution proves runtime compatibility. The fixture archive uses one node's local storage. Verify cross-node access using the owner OMV export.

## Owner preflight and rollout

Complete the access, backup, and firewall checks in the [security hardening runbook](security-hardening.md) before making changes to the owner environment.

1. Collect current k3s resource and version information. Inspect n8n main and worker versions, their prior termination reasons, Redis, PostgreSQL server version and volume configuration, and recent events before taking over any workflow schedules. Confirm the target cluster context and test that worker-side DNS and credentials can call the private PA service. Confirm the owner PostgreSQL role and database names from the deployment's secret store.
2. Make a consistent database dump and restore a copy into staging. Create a dedicated runtime login for the PA service and a migration credential that can create the PA schema and inspect the database catalog. Use `\password` in psql or an approved secret-management path. The runtime role must have no ownership or superuser rights. Run the migrator with `--legacy` against an existing restored baseline, check its resulting schema, and compare row counts and representative historical identifiers. The existing public tables stay intact. For a fresh database run the migration job as supplied.
3. Create the owner namespace. Provision a dedicated retained NFS archive on OpenMediaVault using the example PV and PVC as a template. Configure the export so UID/GID 10001 can write without changing ownership of unrelated shares. Verify mount, write, read, atomic rename, checksum, and reschedule on different eligible nodes. Ensure the actual owner ingress policy matches its n8n namespace and pod labels. Apply the [Base44 patch](base44-patch.md) in a test app and verify its outbound contract.
4. Verify the service's external adapters from the owner environment. Keep actionable publishing disabled while doing this: check approved provider and collection routes, a Firefox browser session with cleanup, exact Ollama model names and structured responses for all five roles, the OHLCV sample and freshness, and Rocket.Chat access to the designated test room. Validate the approved strategy and the separate feedback policy. Record failure of any dependency by its name.
5. Set the owner image digest and prepare the owner configuration from the example. Use a new Job name in [migration-release.yaml](../k3s/owner/migration-release.yaml) whenever the migration image, command, or pod specification changes. Set `PA_OWNER_MIGRATION_JOB` to that exact name before deployment. Completed Jobs remain available for audit and their pod specifications are immutable. The included overlay name is `pa-migrate-0-1-1`. Store runtime settings and credentials in the owner secret store. Create the objects below with local paths to approved files. For a legacy database, add `--legacy` to the migration container command in the release overlay after the restored-copy check. Preserve the original baseline export and its checksum.

```sh
: "${PA_OWNER_CONTEXT:?Set the verified owner Kubernetes context}"
: "${PA_OWNER_MIGRATION_JOB:?Set the migration Job name from migration-release.yaml}"
k() { kubectl --context "$PA_OWNER_CONTEXT" "$@"; }
k apply -f pa-backend/k3s/owner/namespace.yaml
k apply -f "$PA_OMV_PV_MANIFEST"
k -n pa create configmap pa-owner-config --from-file=runtime.json="$PA_RUNTIME_JSON"
k -n pa create secret generic pa-runtime --from-env-file="$PA_RUNTIME_ENV"
k -n pa create secret generic pa-migration --from-env-file="$PA_MIGRATION_ENV"
k apply --dry-run=server -k pa-backend/k3s/owner
k apply -k pa-backend/k3s/owner
k -n pa wait --for=condition=complete "job/$PA_OWNER_MIGRATION_JOB" --timeout=300s
k -n pa rollout status deployment/pa-backend --timeout=300s
```

6. Import into the checked n8n project with the owner credential and `--context "$PA_OWNER_CONTEXT" --namespace n8n --installation owner --service-origin http://pa-backend.pa.svc.cluster.local:8000`. Verify the links while inactive. Run one manual owner-approved shadow run with live evidence and a designated test sink. Confirm no production room is configured for that run. Require an accepted result, actual worker execution, operational evidence, archive checksums, and test-app mirror state before enabling production.
7. Publish the **Tick dispatcher** first and then publish collection and enrichment. On n8n 2.x use `n8n publish:workflow --id=<id>` inside the n8n main container or publish through the editor. Use the verified target-version command for other versions. Enable the bridge, research, and publication schedules after the final smoke run, then enable action signals only after the strategy and OHLCV gates pass. Enable delayed feedback after its separate policy check. Disable an older equivalent schedule before publishing its replacement.

## Backups and restore rehearsal

Back up the PA database and the n8n internal database separately with `pg_dump --format=custom`. Retain role and grant recreation steps or an encrypted reviewed globals export. Save the n8n encryption key separately in the secret store. Snapshot the OMV archive and keep an independent copy plus hashes. Back up the k3s datastore and server token using the documented procedure for the installed datastore. Store backups and tokens in the owner's protected backup system. [PostgreSQL dump and restore](https://www.postgresql.org/docs/18/backup-dump.html) · [K3s backup and restore](https://docs.k3s.io/datastore/backup-restore)

Restore into isolated databases and storage without enabling published n8n workflows or external adapters. Restore required roles before running `pg_restore --exit-on-error`. Run `python tools/migrate.py --check` against the restored PA database, compare the saved identifiers and manifests, then run the fixture checks against the restored state. Confirm n8n can decrypt a fixture credential using the restored key. Record the logical backup time, recovery point, and time to verified service recovery. [n8n backup and restore](https://docs.n8n.io/deploy/host-n8n/keep-n8n-running/backup-and-restore.md)

## Recovery and rollback

- Inspect n8n execution status, worker errors, and PA persisted tasks and publication outcomes together. Alert on missed hourly coverage, growing enrichment backlog, expired leases, model or TA failures, and unresolved publication. Use run and task IDs to correlate records. The database owns release and retry state.
- On a processing interruption, restore the affected dependency and resume its ticks. Allow leases to expire and be claimed by a new attempt. Preserve the saved run cutoff, manifest, and accepted scores during recovery.
- On an unconfirmed Rocket.Chat send, reconcile using the stored room and stable message ID. Leave an unverifiable receipt pending review. Keep the archive, Base44 mirror, and delivery outcomes independent and confirm the final state before changing a destination or replaying publication.
- To roll back, unpublish the relevant PA schedules using `n8n unpublish:workflow --id=<id>` on n8n 2.x or the verified owner-version equivalent. Stop admitting new Base44 requests, allow active work to drain or fence it at the saved claim, and keep PostgreSQL and OMV available. Restore the prior tested image digest and inactive workflow export against a compatible schema. For schema recovery use the verified restore into separate storage, validate it, and explicitly cut over the DSN. Reconcile outbound receipts before publishing any schedule again. Preserve the failed cutover state and logs for review.
