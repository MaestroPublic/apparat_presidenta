/*
TABLE: fed_meta_usas_db

PURPOSE:
Stores USASpending award and action evidence plus FedMeta USAS-specific
enrichment and interpretation.

RAW FIELDS:
Inserted by scraper. Do not alter after insertion.

ENRICHMENT FIELDS:
FedMeta AI may update summaries, classifications, contract escalation,
recipient clustering, agency/sector interpretation, direction, risks,
evidence strength, notes, record_status, processed_at, and updated_at.

fed_meta_id:
Optional reference to a related fed_meta_db master analysis record.
This does not force a one-to-one relationship.

DEC RULE:
Hourly scrape:
    scrape_origin = 'HOURLY'
    dec_id = NULL

DEC-directed scrape:
    scrape_origin = 'DEC_SCRAPE'
    dec_id = related directed_event_catalysts.dec_id
*/

CREATE TABLE IF NOT EXISTS fed_meta_usas_db (
    id BIGSERIAL PRIMARY KEY,

    run_id UUID NOT NULL
        REFERENCES runs(run_id)
        ON DELETE RESTRICT,

    fed_meta_id BIGINT
        REFERENCES fed_meta_db(id)
        ON DELETE SET NULL,

    dec_id BIGINT,

    scraped_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ,

    record_status VARCHAR(30) NOT NULL DEFAULT 'NEW',
    scrape_origin VARCHAR(20) NOT NULL DEFAULT 'HOURLY',

    source_external_id VARCHAR(255),
    source_url TEXT,
    source_published_at TIMESTAMPTZ,

    award_id_fain VARCHAR(100) NOT NULL,
    action_id VARCHAR(255),

    award_type VARCHAR(100),
    award_description TEXT,

    awarding_agency VARCHAR(255),
    awarding_sub_agency VARCHAR(255),

    funding_agency VARCHAR(255),
    funding_sub_agency VARCHAR(255),

    recipient_name VARCHAR(255) NOT NULL,
    recipient_uei VARCHAR(50),
    recipient_duns VARCHAR(50),

    parent_recipient_name VARCHAR(255),

    ticker VARCHAR(10),
    ticker_resolution_status VARCHAR(20) NOT NULL DEFAULT 'UNRESOLVED',

    naics_code VARCHAR(20),
    naics_description TEXT,

    product_or_service_code VARCHAR(20),
    product_or_service_description TEXT,

    place_of_performance_city VARCHAR(255),
    place_of_performance_state VARCHAR(100),
    place_of_performance_country VARCHAR(100),

    awarding_office_name VARCHAR(255),

    action_date DATE,
    obligation_date DATE,
    start_date DATE,
    end_date DATE,

    last_modified_date DATE,

    award_amount NUMERIC(18, 2),
    federal_action_obligation NUMERIC(18, 2),
    total_obligated_amount NUMERIC(18, 2),
    potential_total_value NUMERIC(18, 2),

    action_type VARCHAR(50),
    action_description TEXT,

    is_new_award BOOLEAN,
    is_modification BOOLEAN,
    is_extension BOOLEAN,
    is_cancellation BOOLEAN,
    is_termination BOOLEAN,

    event_summary TEXT,
    verified_facts TEXT,
    interpretation TEXT,
    unknowns_or_caveats TEXT,

    contract_escalation_status VARCHAR(30),
    recipient_cluster_status VARCHAR(30),
    agency_sector_bridge_summary TEXT,

    money_flow_direction VARCHAR(20),
    usas_direction VARCHAR(20),
    materiality_level VARCHAR(20),
    catalyst_relevance VARCHAR(20),

    sector_theme TEXT[] NOT NULL DEFAULT '{}',
    related_entities TEXT[] NOT NULL DEFAULT '{}',
    related_tickers TEXT[] NOT NULL DEFAULT '{}',

    risk_flags TEXT[] NOT NULL DEFAULT '{}',
    caution_tags TEXT[] NOT NULL DEFAULT '{}',
    evidence_links TEXT[] NOT NULL DEFAULT '{}',

    evidence_strength VARCHAR(20),
    urgency VARCHAR(20),
    confidence_level VARCHAR(20),

    analysis_version VARCHAR(100),
    analysis_notes TEXT,

    raw_payload JSONB NOT NULL DEFAULT '{}'::JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fed_meta_usas_db_record_status_check
        CHECK (
            record_status IN (
                'NEW',
                'PROCESSING',
                'PROCESSED',
                'REPROCESS_NEEDED',
                'FAILED',
                'IGNORED',
                'STALE'
            )
        ),

    CONSTRAINT fed_meta_usas_db_scrape_origin_check
        CHECK (
            scrape_origin IN (
                'HOURLY',
                'DEC_SCRAPE'
            )
        ),

    CONSTRAINT fed_meta_usas_db_dec_origin_check
        CHECK (
            (scrape_origin = 'HOURLY' AND dec_id IS NULL)
            OR
            (scrape_origin = 'DEC_SCRAPE' AND dec_id IS NOT NULL)
        ),

    CONSTRAINT fed_meta_usas_db_ticker_resolution_status_check
        CHECK (
            ticker_resolution_status IN (
                'RESOLVED',
                'UNRESOLVED',
                'UNCERTAIN',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT fed_meta_usas_db_award_amount_check
        CHECK (
            award_amount IS NULL
            OR award_amount >= 0
        ),

    CONSTRAINT fed_meta_usas_db_federal_action_obligation_check
        CHECK (
            federal_action_obligation IS NULL
            OR federal_action_obligation >= 0
        ),

    CONSTRAINT fed_meta_usas_db_total_obligated_amount_check
        CHECK (
            total_obligated_amount IS NULL
            OR total_obligated_amount >= 0
        ),

    CONSTRAINT fed_meta_usas_db_potential_total_value_check
        CHECK (
            potential_total_value IS NULL
            OR potential_total_value >= 0
        ),

    CONSTRAINT fed_meta_usas_db_action_type_check
        CHECK (
            action_type IS NULL
            OR action_type IN (
                'NEW_AWARD',
                'OBLIGATION',
                'MODIFICATION',
                'EXTENSION',
                'FUNDING_INCREASE',
                'FUNDING_DECREASE',
                'CANCELLATION',
                'TERMINATION',
                'CORRECTION',
                'OTHER',
                'UNKNOWN'
            )
        ),

    CONSTRAINT fed_meta_usas_db_contract_escalation_status_check
        CHECK (
            contract_escalation_status IS NULL
            OR contract_escalation_status IN (
                'NEW_AWARD',
                'INCREASED',
                'DECREASED',
                'MODIFIED',
                'EXTENDED',
                'CANCELLED',
                'TERMINATED',
                'NO_CHANGE',
                'UNCLEAR'
            )
        ),

    CONSTRAINT fed_meta_usas_db_recipient_cluster_status_check
        CHECK (
            recipient_cluster_status IS NULL
            OR recipient_cluster_status IN (
                'REPEATED_AWARDS',
                'MULTI_AGENCY_CLUSTER',
                'MULTI_PROGRAM_CLUSTER',
                'SINGLE_AWARD',
                'NO_CLUSTER',
                'UNCLEAR'
            )
        ),

    CONSTRAINT fed_meta_usas_db_money_flow_direction_check
        CHECK (
            money_flow_direction IS NULL
            OR money_flow_direction IN (
                'BULLISH',
                'BEARISH',
                'NEUTRAL',
                'MIXED',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT fed_meta_usas_db_usas_direction_check
        CHECK (
            usas_direction IS NULL
            OR usas_direction IN (
                'BULLISH',
                'BEARISH',
                'NEUTRAL',
                'MIXED',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT fed_meta_usas_db_materiality_level_check
        CHECK (
            materiality_level IS NULL
            OR materiality_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'UNKNOWN'
            )
        ),

    CONSTRAINT fed_meta_usas_db_catalyst_relevance_check
        CHECK (
            catalyst_relevance IS NULL
            OR catalyst_relevance IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'NONE',
                'UNKNOWN'
            )
        ),

    CONSTRAINT fed_meta_usas_db_evidence_strength_check
        CHECK (
            evidence_strength IS NULL
            OR evidence_strength IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT fed_meta_usas_db_urgency_check
        CHECK (
            urgency IS NULL
            OR urgency IN (
                'IMMEDIATE',
                'HIGH',
                'MEDIUM',
                'LOW',
                'NONE',
                'UNKNOWN'
            )
        ),

    CONSTRAINT fed_meta_usas_db_confidence_level_check
        CHECK (
            confidence_level IS NULL
            OR confidence_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT fed_meta_usas_db_action_logic_check
        CHECK (
            NOT COALESCE(is_new_award, FALSE)
            OR action_type = 'NEW_AWARD'
        ),

    CONSTRAINT fed_meta_usas_db_cancellation_logic_check
        CHECK (
            NOT COALESCE(is_cancellation, FALSE)
            OR action_type = 'CANCELLATION'
        ),

    CONSTRAINT fed_meta_usas_db_termination_logic_check
        CHECK (
            NOT COALESCE(is_termination, FALSE)
            OR action_type = 'TERMINATION'
        )
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_fed_meta_usas_db_source_external_id
    ON fed_meta_usas_db (source_external_id)
    WHERE source_external_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_fed_meta_usas_db_award_action
    ON fed_meta_usas_db (award_id_fain, action_id)
    WHERE action_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_run_id
    ON fed_meta_usas_db (run_id);

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_fed_meta_id
    ON fed_meta_usas_db (fed_meta_id)
    WHERE fed_meta_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_dec_id
    ON fed_meta_usas_db (dec_id)
    WHERE dec_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_scraped_at
    ON fed_meta_usas_db (scraped_at DESC);

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_award_id_fain
    ON fed_meta_usas_db (award_id_fain);

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_recipient_name
    ON fed_meta_usas_db (recipient_name);

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_parent_recipient_name
    ON fed_meta_usas_db (parent_recipient_name)
    WHERE parent_recipient_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_awarding_agency
    ON fed_meta_usas_db (awarding_agency);

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_ticker
    ON fed_meta_usas_db (ticker)
    WHERE ticker IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_action_date
    ON fed_meta_usas_db (action_date DESC)
    WHERE action_date IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_obligation_date
    ON fed_meta_usas_db (obligation_date DESC)
    WHERE obligation_date IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_record_status
    ON fed_meta_usas_db (record_status);

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_scrape_origin
    ON fed_meta_usas_db (scrape_origin);

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_raw_payload_gin
    ON fed_meta_usas_db
    USING GIN (raw_payload);

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_sector_theme_gin
    ON fed_meta_usas_db
    USING GIN (sector_theme);

CREATE INDEX IF NOT EXISTS idx_fed_meta_usas_db_related_tickers_gin
    ON fed_meta_usas_db
    USING GIN (related_tickers);
