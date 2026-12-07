/*
TABLE: candidacy_slate

PURPOSE:
MetaConsensus-controlled candidate and final-selection table.

ONE ROW:
One candidate ticker/entity within one run.

A RUN:
May contain many candidate rows.

OWNERSHIP:
MetaConsensus controls:
- candidate thesis
- candidate status
- conviction
- final selection
- stock_riser_score
- score freeze state
- technical-analysis interpretation
- setup summary
- final outcome fields

CashMetas:
- read candidate context for assigned DEC tasks and risk scoring
- do not change candidate selection, conviction, final setup, or MC score

DEC:
source_dec_ids is a summary list of related DEC IDs.
DEC records remain the authoritative task/research history.
*/

CREATE TABLE IF NOT EXISTS candidacy_slate (
    id BIGSERIAL PRIMARY KEY,

    run_id UUID NOT NULL
        REFERENCES runs(run_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    ticker VARCHAR(10),
    entity_name VARCHAR(255),

    ticker_resolution_status VARCHAR(20) NOT NULL DEFAULT 'UNRESOLVED',

    candidate_status VARCHAR(40) NOT NULL DEFAULT 'PRELIMINARY',
    candidate_origin VARCHAR(30) NOT NULL DEFAULT 'METACONSENSUS',

    thesis TEXT NOT NULL,
    thesis_last_updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    metas_aligned VARCHAR(20)[] NOT NULL DEFAULT '{}',
    categories_aligned VARCHAR(50)[] NOT NULL DEFAULT '{}',

    source_dec_ids BIGINT[] NOT NULL DEFAULT '{}',
    enrichment_type VARCHAR(100)[] NOT NULL DEFAULT '{}',

    key_catalysts TEXT[] NOT NULL DEFAULT '{}',
    risk_flags TEXT[] NOT NULL DEFAULT '{}',
    contradiction_summary TEXT,

    conviction_level VARCHAR(20) NOT NULL DEFAULT 'PRELIMINARY',
    conviction_reason TEXT,

    fed_meta_risk_score SMALLINT,
    public_meta_risk_score SMALLINT,
    timely_meta_risk_score SMALLINT,
    insider_meta_risk_score SMALLINT,

    technical_score SMALLINT,

    stock_riser_score SMALLINT,

    score_status VARCHAR(30) NOT NULL DEFAULT 'NOT_STARTED',
    score_evidence_summary TEXT,
    scores_frozen_at TIMESTAMPTZ,

    technical_analysis_status VARCHAR(30) NOT NULL DEFAULT 'NOT_STARTED',
    technical_analysis_completed_at TIMESTAMPTZ,
    technical_direction VARCHAR(20),
    technical_analysis_output JSONB NOT NULL DEFAULT '{}'::JSONB,
    ai_tech_agreement VARCHAR(20),

    final_selection_status VARCHAR(30) NOT NULL DEFAULT 'NOT_DECIDED',

    signal_direction VARCHAR(10),

    entry_low NUMERIC(14, 4),
    entry_high NUMERIC(14, 4),
    target_price NUMERIC(14, 4),
    stop_loss NUMERIC(14, 4),

    hold_horizon VARCHAR(20),

    setup_summary TEXT,
    final_signal_reason TEXT,

    rocketchat_posted_at TIMESTAMPTZ,

    feedback_score SMALLINT,
    feedback_notes TEXT,
    outcome_actual TEXT,
    outcome_observed_at TIMESTAMPTZ,

    analysis_version VARCHAR(100),
    notes TEXT,

    CONSTRAINT candidacy_slate_candidate_target_check
        CHECK (
            ticker IS NOT NULL
            OR entity_name IS NOT NULL
        ),

    CONSTRAINT candidacy_slate_ticker_resolution_status_check
        CHECK (
            ticker_resolution_status IN (
                'RESOLVED',
                'UNRESOLVED',
                'UNCERTAIN',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT candidacy_slate_resolved_ticker_check
        CHECK (
            ticker_resolution_status <> 'RESOLVED'
            OR ticker IS NOT NULL
        ),

    CONSTRAINT candidacy_slate_candidate_status_check
        CHECK (
            candidate_status IN (
                'PRELIMINARY',
                'DEC_RESEARCH_ACTIVE',
                'DEC_RESEARCH_COMPLETE',
                'READY_FOR_SCORING',
                'SCORES_FROZEN',
                'TECHNICAL_ANALYSIS_COMPLETE',
                'FINALIZED',
                'WATCHLIST',
                'PASSED',
                'REJECTED',
                'INSUFFICIENT_DATA'
            )
        ),

    CONSTRAINT candidacy_slate_candidate_origin_check
        CHECK (
            candidate_origin IN (
                'METACONSENSUS',
                'ADMIN_BOLO',
                'ADMIN_WATCHLIST',
                'ADMIN_SCREENER',
                'ADMIN_HOLDINGS',
                'FOLLOW_UP'
            )
        ),

    CONSTRAINT candidacy_slate_metas_aligned_check
        CHECK (
            metas_aligned <@ ARRAY[
                'FedMeta',
                'PublicMeta',
                'TimelyMeta',
                'InsiderMeta'
            ]::VARCHAR[]
        ),

    CONSTRAINT candidacy_slate_conviction_level_check
        CHECK (
            conviction_level IN (
                'PRELIMINARY',
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT_DATA'
            )
        ),

    CONSTRAINT candidacy_slate_fed_meta_risk_score_check
        CHECK (
            fed_meta_risk_score IS NULL
            OR fed_meta_risk_score BETWEEN 0 AND 100
        ),

    CONSTRAINT candidacy_slate_public_meta_risk_score_check
        CHECK (
            public_meta_risk_score IS NULL
            OR public_meta_risk_score BETWEEN 0 AND 100
        ),

    CONSTRAINT candidacy_slate_timely_meta_risk_score_check
        CHECK (
            timely_meta_risk_score IS NULL
            OR timely_meta_risk_score BETWEEN 0 AND 100
        ),

    CONSTRAINT candidacy_slate_insider_meta_risk_score_check
        CHECK (
            insider_meta_risk_score IS NULL
            OR insider_meta_risk_score BETWEEN 0 AND 100
        ),

    CONSTRAINT candidacy_slate_technical_score_check
        CHECK (
            technical_score IS NULL
            OR technical_score BETWEEN 0 AND 100
        ),

    CONSTRAINT candidacy_slate_stock_riser_score_check
        CHECK (
            stock_riser_score IS NULL
            OR stock_riser_score BETWEEN 0 AND 100
        ),

    CONSTRAINT candidacy_slate_score_status_check
        CHECK (
            score_status IN (
                'NOT_STARTED',
                'IN_PROGRESS',
                'INSUFFICIENT_DATA',
                'COMPLETE',
                'FROZEN'
            )
        ),

    CONSTRAINT candidacy_slate_scores_frozen_check
        CHECK (
            (score_status <> 'FROZEN' AND scores_frozen_at IS NULL)
            OR (
                score_status = 'FROZEN'
                AND scores_frozen_at IS NOT NULL
                AND fed_meta_risk_score IS NOT NULL
                AND public_meta_risk_score IS NOT NULL
                AND timely_meta_risk_score IS NOT NULL
                AND insider_meta_risk_score IS NOT NULL
                AND stock_riser_score IS NOT NULL
            )
        ),

    CONSTRAINT candidacy_slate_technical_analysis_status_check
        CHECK (
            technical_analysis_status IN (
                'NOT_STARTED',
                'QUEUED',
                'IN_PROGRESS',
                'COMPLETED',
                'INSUFFICIENT_DATA',
                'FAILED'
            )
        ),

    CONSTRAINT candidacy_slate_technical_analysis_completed_at_check
        CHECK (
            technical_analysis_completed_at IS NULL
            OR technical_analysis_status IN (
                'COMPLETED',
                'INSUFFICIENT_DATA',
                'FAILED'
            )
        ),

    CONSTRAINT candidacy_slate_technical_direction_check
        CHECK (
            technical_direction IS NULL
            OR technical_direction IN (
                'BULLISH',
                'BEARISH',
                'NEUTRAL',
                'INSUFFICIENT_DATA'
            )
        ),

    CONSTRAINT candidacy_slate_ai_tech_agreement_check
        CHECK (
            ai_tech_agreement IS NULL
            OR ai_tech_agreement IN (
                'ALIGNED',
                'CONFLICTING',
                'MIXED',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT candidacy_slate_final_selection_status_check
        CHECK (
            final_selection_status IN (
                'NOT_DECIDED',
                'SIGNAL_SELECTED',
                'WATCHLIST',
                'PASSED',
                'REJECTED',
                'INSUFFICIENT_DATA'
            )
        ),

    CONSTRAINT candidacy_slate_signal_direction_check
        CHECK (
            signal_direction IS NULL
            OR signal_direction IN (
                'LONG',
                'SHORT'
            )
        ),

    CONSTRAINT candidacy_slate_hold_horizon_check
        CHECK (
            hold_horizon IS NULL
            OR hold_horizon IN (
                'SWING',
                'POSITION',
                'LONG_TERM'
            )
        ),

    CONSTRAINT candidacy_slate_entry_low_check
        CHECK (
            entry_low IS NULL
            OR entry_low >= 0
        ),

    CONSTRAINT candidacy_slate_entry_high_check
        CHECK (
            entry_high IS NULL
            OR entry_high >= 0
        ),

    CONSTRAINT candidacy_slate_target_price_check
        CHECK (
            target_price IS NULL
            OR target_price >= 0
        ),

    CONSTRAINT candidacy_slate_stop_loss_check
        CHECK (
            stop_loss IS NULL
            OR stop_loss >= 0
        ),

    CONSTRAINT candidacy_slate_entry_range_check
        CHECK (
            entry_low IS NULL
            OR entry_high IS NULL
            OR entry_low <= entry_high
        ),

    CONSTRAINT candidacy_slate_feedback_score_check
        CHECK (
            feedback_score IS NULL
            OR feedback_score BETWEEN 0 AND 100
        ),

    CONSTRAINT candidacy_slate_selected_signal_check
        CHECK (
            final_selection_status <> 'SIGNAL_SELECTED'
            OR (
                ticker IS NOT NULL
                AND signal_direction IS NOT NULL
                AND setup_summary IS NOT NULL
                AND final_signal_reason IS NOT NULL
            )
        )
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_candidacy_slate_run_ticker
    ON candidacy_slate (run_id, UPPER(ticker))
    WHERE ticker IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_candidacy_slate_run_unresolved_entity
    ON candidacy_slate (run_id, LOWER(entity_name))
    WHERE ticker IS NULL
      AND entity_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_run_id
    ON candidacy_slate (run_id);

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_ticker
    ON candidacy_slate (ticker)
    WHERE ticker IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_entity_name
    ON candidacy_slate (entity_name)
    WHERE entity_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_candidate_status
    ON candidacy_slate (candidate_status);

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_final_selection_status
    ON candidacy_slate (final_selection_status);

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_score_status
    ON candidacy_slate (score_status);

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_technical_analysis_status
    ON candidacy_slate (technical_analysis_status);

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_stock_riser_score
    ON candidacy_slate (stock_riser_score DESC)
    WHERE stock_riser_score IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_source_dec_ids_gin
    ON candidacy_slate
    USING GIN (source_dec_ids);

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_metas_aligned_gin
    ON candidacy_slate
    USING GIN (metas_aligned);

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_categories_aligned_gin
    ON candidacy_slate
    USING GIN (categories_aligned);

CREATE INDEX IF NOT EXISTS idx_candidacy_slate_technical_output_gin
    ON candidacy_slate
    USING GIN (technical_analysis_output);
