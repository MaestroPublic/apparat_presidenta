/*
TABLE: directed_event_catalysts

PURPOSE:
DEC is the only directed-research task and result table.

ONE DEC ROW CONTAINS:
- MetaConsensus research task.
- Assigned CashMeta.
- CashMeta result/evidence summary.
- MetaConsensus review/validation decision.
- Optional follow-up relationship.

OWNERSHIP:
MetaConsensus:
- Creates tasks.
- Assigns CashMeta.
- Sets task priority/status.
- Reviews, validates, rejects, or requires follow-up.
- Creates follow-up DEC tasks.

Assigned CashMeta:
- Reads assigned task.
- Runs assigned scrape or re-analysis.
- Inserts raw DEC-scrape evidence into its own source table.
- Updates only its result/evidence fields in this DEC row.
- Does not validate its own result or change candidate selection.

CANDIDATE LINK:
candidate_id is included now.
The candidacy_slate foreign key will be added later after candidacy_slate exists.
*/

CREATE TABLE IF NOT EXISTS directed_event_catalysts (
    dec_id BIGSERIAL PRIMARY KEY,

    run_id UUID NOT NULL
        REFERENCES runs(run_id)
        ON DELETE RESTRICT,

    candidate_id BIGINT,

    parent_dec_id BIGINT
        REFERENCES directed_event_catalysts(dec_id)
        ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    assigned_at TIMESTAMPTZ,
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    reviewed_at TIMESTAMPTZ,

    created_by VARCHAR(30) NOT NULL DEFAULT 'META_CONSENSUS',

    target_ticker VARCHAR(10),
    target_entity VARCHAR(255),
    ticker_resolution_status VARCHAR(20) NOT NULL DEFAULT 'UNRESOLVED',

    candidate_thesis TEXT,

    research_question TEXT NOT NULL,
    confirmation_criteria TEXT,
    contradiction_criteria TEXT,

    assigned_ai VARCHAR(30) NOT NULL,

    research_type VARCHAR(40) NOT NULL,
    priority VARCHAR(20) NOT NULL DEFAULT 'MEDIUM',
    status VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    task_origin VARCHAR(30) NOT NULL DEFAULT 'METACONSENSUS',

    scraper_request JSONB NOT NULL DEFAULT '{}'::JSONB,

    result_summary TEXT,
    result_direction VARCHAR(20),
    result_confidence VARCHAR(20),

    result_evidence_references JSONB NOT NULL DEFAULT '{}'::JSONB,
    result_evidence_links TEXT[] NOT NULL DEFAULT '{}',
    result_source_table_references JSONB NOT NULL DEFAULT '{}'::JSONB,

    result_analysis TEXT,
    result_unknowns_or_caveats TEXT,
    result_risk_flags TEXT[] NOT NULL DEFAULT '{}',

    result_written_at TIMESTAMPTZ,

    review_decision VARCHAR(30),
    review_notes TEXT,

    follow_up_required BOOLEAN NOT NULL DEFAULT FALSE,
    follow_up_question TEXT,

    analysis_version VARCHAR(100),
    notes TEXT,

    CONSTRAINT directed_event_catalysts_target_check
        CHECK (
            target_ticker IS NOT NULL
            OR target_entity IS NOT NULL
        ),

    CONSTRAINT directed_event_catalysts_created_by_check
        CHECK (
            created_by IN (
                'META_CONSENSUS',
                'ADMIN',
                'SYSTEM'
            )
        ),

    CONSTRAINT directed_event_catalysts_ticker_resolution_status_check
        CHECK (
            ticker_resolution_status IN (
                'RESOLVED',
                'UNRESOLVED',
                'UNCERTAIN',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT directed_event_catalysts_assigned_ai_check
        CHECK (
            assigned_ai IN (
                'FED_META',
                'PUBLIC_META',
                'TIMELY_META',
                'INSIDER_META'
            )
        ),

    CONSTRAINT directed_event_catalysts_research_type_check
        CHECK (
            research_type IN (
                'SCRAPE_REQUEST',
                'REANALYSIS_REQUEST',
                'ENTITY_RESOLUTION',
                'CROSS_META_VERIFICATION',
                'CONTRADICTION_CHECK',
                'CATALYST_TIMING_CHECK'
            )
        ),

    CONSTRAINT directed_event_catalysts_priority_check
        CHECK (
            priority IN (
                'HIGH',
                'MEDIUM',
                'LOW'
            )
        ),

    CONSTRAINT directed_event_catalysts_status_check
        CHECK (
            status IN (
                'PENDING',
                'ASSIGNED',
                'IN_PROGRESS',
                'COMPLETED',
                'VALIDATED',
                'INSUFFICIENT_EVIDENCE',
                'FOLLOW_UP_REQUIRED',
                'REJECTED',
                'FAILED',
                'CANCELLED'
            )
        ),

    CONSTRAINT directed_event_catalysts_task_origin_check
        CHECK (
            task_origin IN (
                'METACONSENSUS',
                'ADMIN_INPUT',
                'FOLLOW_UP'
            )
        ),

    CONSTRAINT directed_event_catalysts_result_direction_check
        CHECK (
            result_direction IS NULL
            OR result_direction IN (
                'CONFIRMING',
                'CONTRADICTING',
                'MIXED',
                'NEUTRAL',
                'INSUFFICIENT_DATA',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT directed_event_catalysts_result_confidence_check
        CHECK (
            result_confidence IS NULL
            OR result_confidence IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT directed_event_catalysts_review_decision_check
        CHECK (
            review_decision IS NULL
            OR review_decision IN (
                'ACCEPTED',
                'NEEDS_MORE_RESEARCH',
                'REJECTED',
                'INSUFFICIENT_EVIDENCE'
            )
        ),

    CONSTRAINT directed_event_catalysts_dec_status_review_consistency_check
        CHECK (
            review_decision IS NULL
            OR (
                review_decision = 'ACCEPTED'
                AND status = 'VALIDATED'
            )
            OR (
                review_decision = 'NEEDS_MORE_RESEARCH'
                AND status = 'FOLLOW_UP_REQUIRED'
            )
            OR (
                review_decision = 'REJECTED'
                AND status = 'REJECTED'
            )
            OR (
                review_decision = 'INSUFFICIENT_EVIDENCE'
                AND status = 'INSUFFICIENT_EVIDENCE'
            )
        ),

    CONSTRAINT directed_event_catalysts_completed_at_check
        CHECK (
            completed_at IS NULL
            OR status IN (
                'COMPLETED',
                'VALIDATED',
                'INSUFFICIENT_EVIDENCE',
                'FOLLOW_UP_REQUIRED',
                'REJECTED',
                'FAILED'
            )
        ),

    CONSTRAINT directed_event_catalysts_reviewed_at_check
        CHECK (
            reviewed_at IS NULL
            OR review_decision IS NOT NULL
        ),

    CONSTRAINT directed_event_catalysts_follow_up_check
        CHECK (
            (follow_up_required = FALSE AND follow_up_question IS NULL)
            OR
            (follow_up_required = TRUE AND follow_up_question IS NOT NULL)
        ),

    CONSTRAINT directed_event_catalysts_follow_up_status_check
        CHECK (
            follow_up_required = FALSE
            OR status = 'FOLLOW_UP_REQUIRED'
        )
);

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_run_id
    ON directed_event_catalysts (run_id);

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_candidate_id
    ON directed_event_catalysts (candidate_id)
    WHERE candidate_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_parent_dec_id
    ON directed_event_catalysts (parent_dec_id)
    WHERE parent_dec_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_target_ticker
    ON directed_event_catalysts (target_ticker)
    WHERE target_ticker IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_target_entity
    ON directed_event_catalysts (target_entity)
    WHERE target_entity IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_assigned_ai_status
    ON directed_event_catalysts (assigned_ai, status);

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_priority_status
    ON directed_event_catalysts (priority, status);

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_created_at
    ON directed_event_catalysts (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_follow_up_required
    ON directed_event_catalysts (follow_up_required)
    WHERE follow_up_required = TRUE;

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_scraper_request_gin
    ON directed_event_catalysts
    USING GIN (scraper_request);

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_result_evidence_gin
    ON directed_event_catalysts
    USING GIN (result_evidence_references);

CREATE INDEX IF NOT EXISTS idx_directed_event_catalysts_result_source_references_gin
    ON directed_event_catalysts
    USING GIN (result_source_table_references);
