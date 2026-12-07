/*
TABLE: timely_meta_db

PURPOSE:
Stores TimelyMeta raw event/catalyst evidence plus TimelyMeta enrichment.

RAW FIELDS:
Inserted by scraper. Do not alter after insertion.

ENRICHMENT FIELDS:
TimelyMeta AI may update summaries, classifications, direction, catalyst
relevance, confidence, risks, evidence strength, notes, record_status,
processed_at, and updated_at.

DEC RULE:
Hourly scrape:
    scrape_origin = 'HOURLY'
    dec_id = NULL

DEC-directed scrape:
    scrape_origin = 'DEC_SCRAPE'
    dec_id = related directed_event_catalysts.dec_id
*/

CREATE TABLE IF NOT EXISTS timely_meta_db (
    id BIGSERIAL PRIMARY KEY,

    run_id UUID NOT NULL
        REFERENCES runs(run_id)
        ON DELETE RESTRICT,

    dec_id BIGINT,

    scraped_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ,

    record_status VARCHAR(30) NOT NULL DEFAULT 'NEW',
    scrape_origin VARCHAR(20) NOT NULL DEFAULT 'HOURLY',

    source_type VARCHAR(40) NOT NULL,
    source_name VARCHAR(255),
    source_url TEXT NOT NULL,
    source_external_id VARCHAR(255),

    source_published_at TIMESTAMPTZ,
    source_credibility VARCHAR(20),

    ticker VARCHAR(10),
    entity_name VARCHAR(255) NOT NULL,
    ticker_resolution_status VARCHAR(20) NOT NULL DEFAULT 'UNRESOLVED',

    event_type VARCHAR(40) NOT NULL,
    event_subtype VARCHAR(100),

    event_date TIMESTAMPTZ,
    event_date_status VARCHAR(20) NOT NULL DEFAULT 'UNKNOWN',
    event_timezone VARCHAR(100),

    event_title TEXT,
    event_summary TEXT,
    event_details TEXT,

    is_confirmed BOOLEAN,
    is_estimated BOOLEAN NOT NULL DEFAULT FALSE,
    is_completed BOOLEAN NOT NULL DEFAULT FALSE,
    is_cancelled BOOLEAN NOT NULL DEFAULT FALSE,
    is_delayed BOOLEAN NOT NULL DEFAULT FALSE,

    prior_event_date TIMESTAMPTZ,
    updated_event_date TIMESTAMPTZ,

    related_entities TEXT[] NOT NULL DEFAULT '{}',
    related_tickers TEXT[] NOT NULL DEFAULT '{}',
    sector_theme TEXT[] NOT NULL DEFAULT '{}',

    event_materiality VARCHAR(20),
    catalyst_type VARCHAR(30),
    catalyst_relevance VARCHAR(20),
    timely_direction VARCHAR(20),
    urgency VARCHAR(20),
    evidence_strength VARCHAR(20),
    confidence_level VARCHAR(20),

    risk_flags TEXT[] NOT NULL DEFAULT '{}',
    caution_tags TEXT[] NOT NULL DEFAULT '{}',
    evidence_links TEXT[] NOT NULL DEFAULT '{}',

    analysis_version VARCHAR(100),
    analysis_notes TEXT,

    raw_payload JSONB NOT NULL DEFAULT '{}'::JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT timely_meta_db_record_status_check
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

    CONSTRAINT timely_meta_db_scrape_origin_check
        CHECK (
            scrape_origin IN (
                'HOURLY',
                'DEC_SCRAPE'
            )
        ),

    CONSTRAINT timely_meta_db_dec_origin_check
        CHECK (
            (scrape_origin = 'HOURLY' AND dec_id IS NULL)
            OR
            (scrape_origin = 'DEC_SCRAPE' AND dec_id IS NOT NULL)
        ),

    CONSTRAINT timely_meta_db_source_credibility_check
        CHECK (
            source_credibility IS NULL
            OR source_credibility IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'UNVERIFIABLE'
            )
        ),

    CONSTRAINT timely_meta_db_ticker_resolution_status_check
        CHECK (
            ticker_resolution_status IN (
                'RESOLVED',
                'UNRESOLVED',
                'UNCERTAIN',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT timely_meta_db_event_type_check
        CHECK (
            event_type IN (
                'EARNINGS_DATE',
                'EARNINGS_RELEASE',
                'EARNINGS_CALL',
                'GUIDANCE_UPDATE',
                'INVESTOR_DAY',
                'CONFERENCE_PRESENTATION',
                'PRODUCT_LAUNCH',
                'PRODUCT_EVENT',
                'PARTNERSHIP_EVENT',
                'CUSTOMER_EVENT',
                'MANAGEMENT_EVENT',
                'EXECUTIVE_EVENT',
                'SHAREHOLDER_MEETING',
                'SHAREHOLDER_VOTE',
                'MERGER_DEADLINE',
                'ACQUISITION_CLOSING',
                'SPINOFF_EVENT',
                'RESTRUCTURING_EVENT',
                'DEBT_EVENT',
                'EQUITY_OFFERING',
                'BUYBACK_EVENT',
                'DIVIDEND_EVENT',
                'LEGAL_EVENT',
                'REGULATORY_EVENT',
                'CONTRACT_EVENT',
                'CONFERENCE_EVENT',
                'MACRO_EVENT',
                'OTHER'
            )
        ),

    CONSTRAINT timely_meta_db_event_date_status_check
        CHECK (
            event_date_status IN (
                'CONFIRMED',
                'ESTIMATED',
                'TENTATIVE',
                'DELAYED',
                'CANCELLED',
                'COMPLETED',
                'UNKNOWN'
            )
        ),

    CONSTRAINT timely_meta_db_event_date_logic_check
        CHECK (
            NOT is_cancelled
            OR event_date_status = 'CANCELLED'
        ),

    CONSTRAINT timely_meta_db_event_date_update_logic_check
        CHECK (
            updated_event_date IS NULL
            OR prior_event_date IS NOT NULL
        ),

    CONSTRAINT timely_meta_db_event_materiality_check
        CHECK (
            event_materiality IS NULL
            OR event_materiality IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'UNKNOWN'
            )
        ),

    CONSTRAINT timely_meta_db_catalyst_type_check
        CHECK (
            catalyst_type IS NULL
            OR catalyst_type IN (
                'POSITIVE',
                'NEGATIVE',
                'MIXED',
                'NEUTRAL',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT timely_meta_db_catalyst_relevance_check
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

    CONSTRAINT timely_meta_db_timely_direction_check
        CHECK (
            timely_direction IS NULL
            OR timely_direction IN (
                'BULLISH',
                'BEARISH',
                'NEUTRAL',
                'MIXED',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT timely_meta_db_urgency_check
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

    CONSTRAINT timely_meta_db_evidence_strength_check
        CHECK (
            evidence_strength IS NULL
            OR evidence_strength IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT timely_meta_db_confidence_level_check
        CHECK (
            confidence_level IS NULL
            OR confidence_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT timely_meta_db_source_deduplication
        UNIQUE (run_id, source_url)
);

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_run_id
    ON timely_meta_db (run_id);

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_scraped_at
    ON timely_meta_db (scraped_at DESC);

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_event_date
    ON timely_meta_db (event_date)
    WHERE event_date IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_ticker
    ON timely_meta_db (ticker)
    WHERE ticker IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_entity_name
    ON timely_meta_db (entity_name);

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_event_type
    ON timely_meta_db (event_type);

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_record_status
    ON timely_meta_db (record_status);

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_scrape_origin
    ON timely_meta_db (scrape_origin);

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_dec_id
    ON timely_meta_db (dec_id)
    WHERE dec_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_event_date_status
    ON timely_meta_db (event_date_status);

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_timely_direction
    ON timely_meta_db (timely_direction)
    WHERE timely_direction IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_raw_payload_gin
    ON timely_meta_db
    USING GIN (raw_payload);

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_related_tickers_gin
    ON timely_meta_db
    USING GIN (related_tickers);

CREATE INDEX IF NOT EXISTS idx_timely_meta_db_sector_theme_gin
    ON timely_meta_db
    USING GIN (sector_theme);
