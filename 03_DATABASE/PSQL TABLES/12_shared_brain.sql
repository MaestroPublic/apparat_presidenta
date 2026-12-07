/*
TABLE: shared_brain

PURPOSE:
Durable evidence-backed memory shared across CashMetas and MetaConsensus.

USE FOR:
- Confirmed entity/ticker resolutions.
- Recurring patterns across runs.
- Cross-domain convergence observations.
- Catalyst/timing relationships.
- Important contradictions.
- Sector themes.
- Durable risk flags.
- Outcome lessons after candidate performance is known.
- Reusable research notes with evidence references.

DO NOT USE FOR:
- Raw scraper payloads.
- Full DataReports.
- Temporary scratch work.
- Unsupported predictions.
- Private reasoning.
- Duplicate source records.

OWNERSHIP:
CashMetas may create/update their own domain-backed entries.
MetaConsensus may create/update cross-domain findings, resolved contradictions,
entity mappings, and outcome lessons.
*/

CREATE TABLE IF NOT EXISTS shared_brain (
    brain_id BIGSERIAL PRIMARY KEY,

    run_id UUID NOT NULL
        REFERENCES runs(run_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    source_ai VARCHAR(30) NOT NULL,

    brain_type VARCHAR(30) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',

    title VARCHAR(500) NOT NULL,
    content TEXT NOT NULL,

    confidence_level VARCHAR(20) NOT NULL DEFAULT 'MEDIUM',

    related_tickers TEXT[] NOT NULL DEFAULT '{}',
    related_entities TEXT[] NOT NULL DEFAULT '{}',
    related_sectors TEXT[] NOT NULL DEFAULT '{}',
    related_dec_ids BIGINT[] NOT NULL DEFAULT '{}',

    evidence_references JSONB NOT NULL DEFAULT '{}'::JSONB,
    source_table_references JSONB NOT NULL DEFAULT '{}'::JSONB,
    evidence_links TEXT[] NOT NULL DEFAULT '{}',

    valid_from TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ,
    last_reviewed_at TIMESTAMPTZ,

    analysis_version VARCHAR(100),
    notes TEXT,

    CONSTRAINT shared_brain_source_ai_check
        CHECK (
            source_ai IN (
                'FED_META',
                'PUBLIC_META',
                'TIMELY_META',
                'INSIDER_META',
                'META_CONSENSUS',
                'ADMIN',
                'SYSTEM'
            )
        ),

    CONSTRAINT shared_brain_brain_type_check
        CHECK (
            brain_type IN (
                'ENTITY_RESOLUTION',
                'PATTERN',
                'CONVERGENCE',
                'CATALYST',
                'CONTRADICTION',
                'SECTOR_THEME',
                'RISK_FLAG',
                'OUTCOME_LESSON',
                'RESEARCH_NOTE'
            )
        ),

    CONSTRAINT shared_brain_status_check
        CHECK (
            status IN (
                'ACTIVE',
                'SUPERSEDED',
                'EXPIRED',
                'ARCHIVED'
            )
        ),

    CONSTRAINT shared_brain_confidence_level_check
        CHECK (
            confidence_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT shared_brain_expiry_check
        CHECK (
            expires_at IS NULL
            OR expires_at > valid_from
        ),

    CONSTRAINT shared_brain_reviewed_at_check
        CHECK (
            last_reviewed_at IS NULL
            OR last_reviewed_at >= created_at
        )
);

CREATE INDEX IF NOT EXISTS idx_shared_brain_run_id
    ON shared_brain (run_id);

CREATE INDEX IF NOT EXISTS idx_shared_brain_source_ai
    ON shared_brain (source_ai);

CREATE INDEX IF NOT EXISTS idx_shared_brain_brain_type
    ON shared_brain (brain_type);

CREATE INDEX IF NOT EXISTS idx_shared_brain_status
    ON shared_brain (status);

CREATE INDEX IF NOT EXISTS idx_shared_brain_active_validity
    ON shared_brain (status, valid_from DESC)
    WHERE status = 'ACTIVE';

CREATE INDEX IF NOT EXISTS idx_shared_brain_expires_at
    ON shared_brain (expires_at)
    WHERE expires_at IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_shared_brain_related_tickers_gin
    ON shared_brain
    USING GIN (related_tickers);

CREATE INDEX IF NOT EXISTS idx_shared_brain_related_entities_gin
    ON shared_brain
    USING GIN (related_entities);

CREATE INDEX IF NOT EXISTS idx_shared_brain_related_sectors_gin
    ON shared_brain
    USING GIN (related_sectors);

CREATE INDEX IF NOT EXISTS idx_shared_brain_related_dec_ids_gin
    ON shared_brain
    USING GIN (related_dec_ids);

CREATE INDEX IF NOT EXISTS idx_shared_brain_evidence_references_gin
    ON shared_brain
    USING GIN (evidence_references);

CREATE INDEX IF NOT EXISTS idx_shared_brain_source_table_references_gin
    ON shared_brain
    USING GIN (source_table_references);
