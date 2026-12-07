# Operational status and recovery

The authenticated private `GET /v1/status` reports the configured environment, fixture state, active run, last source attempt and success times, enrichment backlog and age, ready jobs, expired leases, recent failures, and publication jobs requiring repair. It omits run configuration and integration credentials. A separate read of `/health/ready` verifies the installed migration versions and file checksums.

Use `python -m tools.pa_ops` from `pa-backend` or inside the PA container with `PA_DATABASE_URL` already supplied through its runtime Secret. Confirm the target cluster context and database before using a recovery command. The commands schedule or record database state. The normal publication tick handles external adapter calls later.

```sh
python -m tools.pa_ops status
python -m tools.pa_ops retry-publication <failed-job-id>
python -m tools.pa_ops stop-research <run-id> --reason "Describe the recorded reason"
```

- **Retry publication** accepts a terminal failed job ID from `/v1/status`. For an archive or Base44 mirror, restore the dependency and enqueue a new attempt using the original job input. For delivery, the replacement only looks up the original Rocket.Chat message IDs. If confirmation is absent, the run retains its failed or uncertain state. Repeating the command with the same failed ID returns the same repair job. If that repair exhausts its own attempts, further recovery uses the new failed ID.
- **Stop research** applies before the run enters publication. It fences outstanding research leases, records the reason and any completed reports, and moves the failed run to archival and the configured failure-notice policy. Once publication closes, intake reopens. The stopped run leaves its evidence available for future research.
- **Verify recovery** with `status` and the run state. Archive and delivery receipt repairs can promote the closed operational status and queue a newer Base44 mirror. Accepted scores and the saved summary remain as committed. The database retains the failed and repaired job records.
