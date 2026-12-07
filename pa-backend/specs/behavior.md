# Presidential Apparatus v1

## Authority and reconciliation

The final build directive and order of operations define research behavior. The five current Markdown prompts define domain responsibilities. Versioned application contracts own persistence and transport fields. The historical SQL and scraper are migration and design inputs.

| Requirement | Implementation and acceptance |
|---|---|
| Continuous collection | An hourly UTC slot identifies each source attempt. The collector retains the raw response before processing items. Native item identity is scoped to source, content changes create revisions, and an unresolved identity is recorded as a rejected item. Background evidence needs no research run. |
| Manual research | Base44 stamps an admin request. A private outbound bridge admits it once. A competing request returns the active run ID. An acknowledged request retains its original cutoff across retries. |
| Evidence | Admit and pin eligible enriched revisions as of the request timestamp. Tag evidence by selection reason. A failed run leaves its ordinary evidence eligible. Only a run-owned DEC result introduces new evidence after cutoff. Membership and evidence references are immutable. |
| Reports | Queue reports for FedMeta, PublicMeta, TimelyMeta, and InsiderMeta. Wait for four terminal outcomes. Two or three usable reports are degraded participation. Zero or one ends normal synthesis. Retain attributed compilation independently of derived synthesis. |
| DEC | MetaConsensus proposes keyed tasks of type `SCRAPE_REQUEST` or `REANALYSIS_REQUEST`. Assignment, source permissions, task ancestry, and attempt bounds are application policy. Agents return cited results. MetaConsensus reviews and may propose bounded follow-ups. |
| Scoring | A CashMeta has an eligible job only after a usable report. Record `SCORED`, `UNAVAILABLE`, `FAILED`, and `NOT_ELIGIBLE` outcomes. An unavailable response may be redispatched using the configured pre-close policy and a fresh job identity. Retain the first accepted number permanently. Accept the riser score before creating any TA job. |
| Technical and final | Existing OHLCV inputs feed a versioned calculation. Preserve inputs and indicators. Failed technical review prevents that ticker from becoming a normal selected signal. Selection requires approved strategy, evidenced setup, valid long geometry, and recorded assessments. No risk average or numerical investment gate. |
| Delivery and learning | Commit immutable artifacts first. Archive, mirror, and send via independently recoverable jobs. A timeout can mean the chat server accepted the message. Resolve by stable message ID before resending. Observe delayed outcomes with a versioned, approved policy and separately recorded provenance. |

## Ownership and workflow graph

The migration identity owns DDL. The runtime identity is granted specific table operations and uses conditional lease updates. The API bearer authorizes private n8n control traffic. Base44 admin sessions own request creation. Its bridge token grants configuration export, queue reads, and scoped mirror writes. Selenium, models, market data, and delivery each have configured endpoints. Model output is validated data with no direct SQL, filesystem, or credential access.

| n8n entry | Durable work graph |
|---|---|
| `collection` | UTC hourly slot → source fetch → raw response → evidence revisions |
| `enrichment` | Pending revisions → domain enrichment → optional FedMeta normalization |
| `bridge` | Outbound config/request polling → idempotent admission → status mirror |
| `research` | Reports → compilation and synthesis → DEC assignment and review → independent risk → riser → technical calculation → final decisions → atomic summary |
| `publication` | Committed results → archive, Base44 mirrors, and policy-selected chat delivery → close |
| `feedback` | Due observations → existing OHLCV input → approved evaluation → durable result |

Expanded run phases are `REPORTS`, `SYNTHESIS`, `DIRECTED`, `RISK`, `RISER`, `TECHNICAL`, `FINALIZING`, `PUBLISHING`, and `CLOSED`. Run outcomes are independent from delivery and archive state. Task leases fence stale workers; completed jobs keep their result and key for replay safety. All external work runs outside database transactions. Default operational bounds are set in the example configuration and validated at intake. A single tick processes a bounded number of claims and subsequent scheduled ticks continue the graph.

## Model outputs

The JSON contract applies after user content and source evidence have been provided as data. Evidence references carry a record type and decimal-string identifiers. The service verifies each returned reference against task input. CashMeta risk sees the candidate thesis, that agent's own report and scoped evidence, and its own reviewed DEC work. It does not receive other numerical assessments or TA. MetaConsensus synthesizes and scores against fixed input revisions and receives TA only at final review.

## Publication contract

Base44 mirrors have deterministic identifiers and version metadata. The bridge acknowledges persisted work and publishes at least once, so consumers must upsert. Rocket.Chat delivery is identified by run and destination. OMV archive writes use deterministic paths, content checksums, and a final manifest. A failed archive records its outcome without changing the committed research. Feedback is scheduled from selected setup records and runs when its approved policy and corresponding input data are available.

## Operator recovery

`GET /v1/status` is an authenticated read of active state, collection coverage, enrichment backlog, expired leases, and unresolved publication jobs. An operator may enqueue one fresh attempt for a terminal archive or mirror job, preserving the original input and result history. A delivery repair only looks up the stable message IDs and records a verified receipt. Completed repairs update operational status and enqueue its Base44 mirror in one transaction. The operator may explicitly close an unfinished, stuck research run as failed, fence outstanding research leases, and send it to publication for archival. Failed research retains its evidence for subsequent runs.
