/*
TABLE: workflow_events

PURPOSE:
Append-only operational audit log for one Presidential Apparatus run.

Primary writer:
- n8n workflows

Use this table to record meaningful system actions such as:
- RUN_STARTED
- SCRAPE_STARTED
- SCRAPE_COMPLETED
- RECORDS_CLAIMED
- AGENT_PROCESSING_COMPLETED
- DATAREPORT_SAVED
- CANDIDATE_CREATED
- DEC_CREATED
- DEC_ASSIGNED
- DEC_COMPLETED
- DEC_VALIDATED
- DEC_REJECTED
- SCORES_FROZEN
- TECHNICAL_ANALYSIS_STARTED
- TECHNICAL_ANALYSIS_COMPLETED
- RUN_FINALIZED
- WORKFLOW_FAILED

Do not store:
- Raw source payloads
- Full AI prompts
- Full DataReports
- Full AI responses
- Large scraper output

event_payload should contain only small operational details.
*/

CREATE TABLE IF NOT EXISTS workflow_events (
    event_id BIGSERIAL PRIMARY KEY,

    run_id UUID NOT NULL
        REFERENCES runs(run_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    event_type VARCHAR(60) NOT NULL,

    entity_type VARCHAR(50),

    /*
    ID of the affected table row when applicable.

    Examples:
    - public_meta_db.id
    - timely_meta_db.id
    - insider_meta_db.id
    - fed_meta_db.id
    - directed_event_catalysts.dec_id
    - candidacy_slate.id

    This intentionally does not have a foreign key because entity_id can point
    to different tables depending on entity_type.
    */
    entity_id BIGINT,

    actor_type VARCHAR(30) NOT NULL,

    actor_name VARCHAR(100),

    event_status VARCHAR(20) NOT NULL DEFAULT 'SUCCESS',

    message TEXT,

    event_payload JSONB NOT NULL DEFAULT '{}'::JSONB,

    CONSTRAINT workflow_events_event_type_check
        CHECK (
            event_type IN (
                'RUN_STARTED',
                'RUN_STATUS_UPDATED',
                'RUN_FINALIZED',
                'RUN_CANCELLED',

                'SCRAPE_STARTED',
                'SCRAPE_COMPLETED',
                'SCRAPE_FAILED',

                'RECORDS_CLAIMED',
                'RECORDS_RELEASED',
                'AGENT_PROCESSING_STARTED',
                'AGENT_PROCESSING_COMPLETED',
                'AGENT_PROCESSING_FAILED',

                'DATAREPORT_STARTED',
                'DATAREPORT_SAVED',
                'DATAREPORT_FAILED',

                'CANDIDATE_CREATED',
                'CANDIDATE_UPDATED',
                'CANDIDATE_STATUS_UPDATED',

                'DEC_CREATED',
                'DEC_ASSIGNED',
                'DEC_STARTED',
                'DEC_COMPLETED',
                'DEC_VALIDATED',
                'DEC_REJECTED',
                'DEC_FOLLOW_UP_REQUIRED',
                'DEC_FAILED',
                'DEC_CANCELLED',

                'SCORING_STARTED',
                'SCORES_FROZEN',
                'SCORING_FAILED',

                'TECHNICAL_ANALYSIS_STARTED',
                'TECHNICAL_ANALYSIS_COMPLETED',
                'TECHNICAL_ANALYSIS_FAILED',

                'SHARED_BRAIN_CREATED',
                'SHARED_BRAIN_UPDATED',
                'SHARED_BRAIN_ARCHIVED',

                'ROCKETCHAT_DELIVERY_STARTED',
                'ROCKETCHAT_DELIVERY_COMPLETED',
                'ROCKETCHAT_DELIVERY_FAILED',

                'WORKFLOW_RETRY',
                'WORKFLOW_FAILED',
                'MANUAL_INTERVENTION'
            )
        ),

    CONSTRAINT workflow_events_entity_type_check
        CHECK (
            entity_type IS NULL
            OR entity_type IN (
                'RUN',
                'PUBLIC_META_RECORD',
                'TIMELY_META_RECORD',
                'INSIDER_META_RECORD',
                'FED_META_RECORD',
                'FED_META_SEC_RECORD',
                'FED_META_COT_RECORD',
                'FED_META_USAS_RECORD',
                'DEC',
                'CANDIDATE',
                'SHARED_BRAIN_ENTRY',
                'DATAREPORT',
                'TECHNICAL_ANALYSIS',
                'ROCKETCHAT'
            )
        ),

    CONSTRAINT workflow_events_actor_type_check
        CHECK (
            actor_type IN (
                'N8N',
                'ORCHESTRATOR',
                'SCRAPER',
                'AI_WORKFLOW',
                'META_CONSENSUS',
                'FED_META',
                'PUBLIC_META',
                'TIMELY_META',
                'INSIDER_META',
                'TECHNICAL_ANALYSIS',
                'SYSTEM',
                'ADMIN'
            )
        ),

    CONSTRAINT workflow_events_event_status_check
        CHECK (
            event_status IN (
                'STARTED',
                'SUCCESS',
                'FAILED',
                'SKIPPED',
                'RETRYING',
                'CANCELLED'
            )
        ),

    CONSTRAINT workflow_events_entity_id_requires_type_check
        CHECK (
            entity_id IS NULL
            OR entity_type IS NOT NULL
        )
);

CREATE INDEX IF NOT EXISTS idx_workflow_events_run_created_at
    ON workflow_events (run_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_workflow_events_event_type
    ON workflow_events (event_type);

CREATE INDEX IF NOT EXISTS idx_workflow_events_entity
    ON workflow_events (entity_type, entity_id)
    WHERE entity_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_workflow_events_actor
    ON workflow_events (actor_type, actor_name)
    WHERE actor_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_workflow_events_failed
    ON workflow_events (run_id, created_at DESC)
    WHERE event_status = 'FAILED';

CREATE INDEX IF NOT EXISTS idx_workflow_events_payload_gin
    ON workflow_events
    USING GIN (event_payload);
