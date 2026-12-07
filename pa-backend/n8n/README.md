# n8n workflow package

All seven JSON assets ship inactive. The installer binds the internal service origin, one n8n **HTTP Header Auth** credential, and the instance-specific dispatcher workflow ID. It imports the workflows into one n8n project and re-exports them to verify publication state, links, node versions, and credentials. Publish the dispatcher before any caller schedule. Manual test executions can use its draft in the pinned n8n runtime. [n8n published sub-workflow execution](https://github.com/n8n-io/n8n/blob/n8n%402.49.7/packages/cli/src/workflow-execute-additional-data.ts#L195)

| Workflow | Timing in UTC | PA tick responsibility |
|---|---|---|
| Collection | Every minute at second 5 | Register each approved source once in its UTC hourly slot. Claim due source attempts and retries. |
| Enrichment | Every five minutes at second 10 | Claim and process due CashMeta enrichment and normalization. |
| Research | Every minute at second 20 | Advance admitted runs through reporting, DEC, scoring, technical review, and finalization. A tick with no admitted run has no research to dispatch. |
| Base44 bridge | Every minute at second 0 | Poll for approved configuration and admin-created run requests. |
| Publication | Every minute at second 35 | Claim and process independent Base44 mirror, Rocket.Chat, and archive jobs. |
| Delayed feedback | Every fifteen minutes at second 45 | Process due outcome evaluations under the pinned feedback policy. |
| Tick dispatcher | Called as a sub-workflow | Perform the authenticated POST to the PA service and return its processing count. |

The workflow ID is stable for a specified installation name. Keep that name unchanged for upgrades. The installer refuses to overwrite a published workflow or repurpose an existing workflow with a conflicting ID or name. The manually callable nodes use the same dispatcher as the schedules. The service rechecks authorization and database state on every tick. See [the runbook](../docs/runbook.md) for installation, activation, and recovery.
