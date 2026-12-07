# Project walkthrough and first run

PA is ready to try with synthetic data. Production activation follows a successful k3s fixture run and a separate owner-environment check. The fixture generates its own evidence and responses, uses an isolated PostgreSQL database, and replaces Base44 and Rocket.Chat with synthetic adapters.

## Follow one run through the files

1. **Collect.** n8n triggers the PA service every minute. The service records one collection slot per approved source per UTC hour and uses later ticks to claim retries. Collectors retain the original responses. CashMeta roles then enrich eligible evidence.
2. **Research.** A Base44 admin request enters PostgreSQL through the outbound bridge. The service pins evidence to the request time, resolves the four CashMeta report outcomes, and requires at least two usable reports before synthesis. MetaConsensus can request directed research. Eligible CashMetas score downside risk independently, then MetaConsensus accepts a riser score before technical analysis runs.
3. **Publish.** The service ranks qualifying long setups and commits a report. Separate jobs archive it, mirror results into Base44, and deliver to Rocket.Chat according to the configured policy. PostgreSQL retains status and attempt history. A run can complete without a signal.

| Path | What it does and when to edit it |
|---|---|
| `pa-backend/pa/api.py` | Private HTTP entry point. Use it to trace a tick request, authentication, health, or run status. |
| `pa-backend/pa/engine.py` | Research and publication orchestration. Change it when the order or behavior of a stage changes. |
| `pa-backend/pa/store.py` | PostgreSQL transactions, leases, evidence, scoring, and recovery. Change it when how the service persists or retrieves state changes. |
| `pa-backend/pa/policy.py` | Validates configuration, model output, evidence references, and signal ranking rules. |
| `pa-backend/pa/adapters.py`, `adapter_sources.py`, `adapter_errors.py` | Integrations with sources, Firefox, models, Base44, OHLCV, and Rocket.Chat. These translate provider requests and responses into PA contracts. |
| `pa-backend/pa/technical.py`, `publication.py`, `archive.py` | Indicator calculations, report and delivery formatting, feedback evaluation, and checksummed archive writes. |
| `pa-backend/pa/fixtures.py`, `fixtures/`, `tests/` | Synthetic adapters, fixture configuration, and checks for both expected behavior and failures. |
| `pa-backend/specs/` | Read this before changing an interface. `behavior.md` defines the rules, `openapi.json` defines HTTP, and the two schemas define model and adapter data. |
| `pa-backend/migrations/` | `001_pa.sql` creates the active schema. `002_collection_observations.sql` adds collection provenance. `legacy-baselines.json` identifies recognized upgrade inputs. Add future changes in a new migration file. |
| `pa-backend/n8n/workflows/` | Seven inactive workflow exports. `dispatch.json` calls the private service. The other files trigger collection, enrichment, research, the Base44 bridge, publication, and feedback. |
| `pa-backend/k3s/base/`, `fixture/`, `owner/` | Shared PA Service, Deployment, and migration Job. `fixture` adds a disposable database, Redis, n8n, and storage. `owner` is the deployment overlay for the existing services. |
| `pa-backend/Dockerfile`, `requirements.txt` | Build the Linux service image and pin its Python dependencies. Run the build from the checkout root so Docker can copy the sibling prompt directory. |
| `pa-backend/tools/` | `migrate.py` applies and verifies SQL. `install_n8n.py` binds workflow IDs and credentials. `fixture_secrets.py` and `smoke_fixture.py` set up and check the fixture. `pa_ops.py` inspects and repairs jobs. `build_release.py` creates the transferable source archive. |
| `02_AI_PROMPTS/`, `03_DATABASE/` | Current prompt references and historical schema fixtures. The service uses `pa-backend/migrations/` for active schema changes. |

The original working folder also contains system-design documents, a cluster inventory, a Base44 handoff, and older n8n examples. The export selects the backend, current prompts, and schema fixtures required to run the project tests. The inventory and other owner working references stay in the working folder.

## 1. Check the source on Windows

Open PowerShell at the checkout root, where `README.md`, `02_AI_PROMPTS`, and `pa-backend` appear together. Python 3.12 and Git are sufficient for the default test run.

```powershell
Set-Location pa-backend
python --version
python -m venv .venv
& '.venv/Scripts/python.exe' -m pip install -r requirements.txt pytest==8.4.2
& '.venv/Scripts/python.exe' -m pytest
Set-Location ..
```

If `.venv` is already present and working, use its Python executable. Tests marked skipped require a disposable PostgreSQL server and a compatible `psql` client. The [backend README](../README.md) lists the environment variables for those tests. The [release report](release-verification.md) records the results from the full disposable suite.

## 2. Run the isolated fixture on Linux k3s

Run these commands in Bash from the checkout root. Use a Linux host with an authorized Kubernetes context, a container builder on the Linux host or another authorized machine, and a registry the k3s nodes can pull from. A remote Linux host can use the Git checkout directly. Verify the context and storage before creating resources. [k3s quick start](https://docs.k3s.io/quick-start) · [k3s registry configuration](https://docs.k3s.io/installation/private-registry)

```bash
kubectl config get-contexts
export PA_FIXTURE_CONTEXT='YOUR_FIXTURE_CONTEXT'
k() { kubectl --context "$PA_FIXTURE_CONTEXT" "$@"; }
k get nodes -L kubernetes.io/arch
k get storageclass local-path
```

Build for the architecture listed on the target nodes. Replace the registry and namespace in the example with a repository you can push to. Save the digest Docker reports and set it in `pa-backend/k3s/fixture/kustomization.yaml` in your deployment checkout. This tells k3s which exact PA build to start. The `newName` is the repository without a tag, and `digest` is the `sha256:...` value. Remove the example `newTag` when setting the digest. Use the [runbook](runbook.md) for registry and pod settings. [Docker platform builds](https://docs.docker.com/build/building/multi-platform/)

```bash
export PA_BUILT_IMAGE='YOUR_REGISTRY/YOUR_NAMESPACE/pa-backend:0.1.1'
docker build -f pa-backend/Dockerfile -t "$PA_BUILT_IMAGE" .
docker run --rm --entrypoint python "$PA_BUILT_IMAGE" -c 'import os; from pathlib import Path; import pa.api; assert os.getuid() == 10001; assert Path("tools/migrate.py").read_bytes(); assert Path("reference/02_AI_PROMPTS/MetaConsensus.md").read_bytes()'
docker push "$PA_BUILT_IMAGE"
docker inspect "$PA_BUILT_IMAGE" --format '{{json .RepoDigests}}'
```

Once the fixture overlay points to that image, apply it in the fixture context. The migration Job creates the database schema before the API is usable. Generate the fixture secrets once for a fresh fixture database and retain them for subsequent restarts.

```bash
set -o pipefail
k kustomize pa-backend/k3s/fixture
k apply -f pa-backend/k3s/fixture/namespace.yaml
python3 pa-backend/tools/fixture_secrets.py | k create -f -
k apply --dry-run=server -k pa-backend/k3s/fixture
k apply -k pa-backend/k3s/fixture
k -n pa-fixture wait --for=condition=complete job/pa-migrate-v1 --timeout=300s
k -n pa-fixture rollout status deployment/pa-backend --timeout=300s
k -n pa-fixture rollout status deployment/n8n-main --timeout=300s
k -n pa-fixture rollout status deployment/n8n-worker --timeout=300s
```

Start a loopback port-forward in one terminal. In another Bash terminal, set the same `PA_FIXTURE_CONTEXT`, define `k` again, and run the smoke check. The credential passes to the child process without printing its value.

```bash
k -n pa-fixture port-forward svc/pa-backend 18000:8000 --address=127.0.0.1
```

```bash
PA_FIXTURE_TOKEN="$(k -n pa-fixture get secret pa-runtime -o jsonpath='{.data.PA_API_TOKEN}' | base64 --decode)" \
  python3 pa-backend/tools/smoke_fixture.py
```

On a fresh fixture, expect an accepted run to reach `CLOSED` with a synthetic signal, confirmed synthetic delivery, and a saved archive. This verifies the backend directly. Follow the [n8n setup in the runbook](runbook.md#isolated-fixture-deployment) to open the editor, create the fixture Header Auth credential, and import the seven workflows using `--context "$PA_FIXTURE_CONTEXT"`. Verify the import, publish the dispatcher, then run Collection in the editor and confirm worker execution. Collection can return `processed: 0` if the smoke run already filled the current hourly slot.

## 3. Work from GitHub

Use the portable release as the source for the initial import. It includes the checkout README, Git settings, all required source files, and the fixtures. Its working references and generated scratch data are outside that export. Keep actual credentials, live configuration, approved strategy records, and kubeconfig in the owner environment. [GitHub's guide to importing local code](https://docs.github.com/en/migrations/importing-source-code/using-the-command-line-to-import-source-code/adding-locally-hosted-code-to-github)

For an existing repository, clone it first and work on a branch from its current default branch. Extract the release into a separate folder and copy the selected files into the clone. Review any README or other files that already exist before replacing them. Review the staged paths and whitespace with `git diff --cached --stat` and `git diff --cached --check`. Publish the branch through the signed-in GitHub account and review the changes before merging into the default branch.

Keep deployment changes separate from repository hosting. A GitHub repository holds source and history. The Linux k3s host runs the backend, and Base44 and Rocket.Chat connect only when the owner configuration is ready.

For a Linux host reached through Tailscale SSH, sign this workstation into the approved tailnet through Tailscale's client. Grant access to the fixture host and designated Linux account through the tailnet policy. Connect over the tailnet using that account and a Kubernetes context authorized for fixture work. A loopback port-forward can remain private when accessed through an SSH tunnel. [Tailscale SSH](https://tailscale.com/docs/features/tailscale-ssh)

## 4. Prepare the owner environment

After the backend and worker pass on the fixture, follow the [owner rollout](runbook.md#owner-preflight-and-rollout). Start with an owner-approved PostgreSQL backup and restore rehearsal, then verify the exact owner n8n runtime, local models, approved source registry, volume permissions, and the existing OHLCV handoff. The [Base44 patch](base44-patch.md) adds the admin action and the outbound bridge. Test one owner shadow run with delivery isolated before enabling production. The separate approved outcome policy enables delayed feedback later.
