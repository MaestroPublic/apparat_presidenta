# Presidential Apparatus

Presidential Apparatus is a locally hosted stock-research backend. It collects source evidence hourly and runs formal long-only research when a Base44 admin requests it. n8n schedules the work, PostgreSQL holds authoritative state, and the PA service executes and validates the research stages. OpenMediaVault holds run archives. k3s runs the private services.

Start with [Project walkthrough and first run](pa-backend/docs/first-run.md). It explains the files, the Windows development check, the isolated k3s fixture, and how to bring this project into a GitHub repository.

| Where to look | What it covers |
|---|---|
| [Backend](pa-backend/README.md) | Code, tests, runtime contracts, and installation links |
| [Current role prompts](02_AI_PROMPTS/) | Reference prompts bundled with the backend image |
| [Historical database schemas](03_DATABASE/) | Upgrade inputs used by the PostgreSQL compatibility tests |
| [Installation runbook](pa-backend/docs/runbook.md) | Fixture deployment, owner rollout, backups, and rollback |
| [Verification report](pa-backend/docs/release-verification.md) | Tested behavior and pending owner-environment checks |
