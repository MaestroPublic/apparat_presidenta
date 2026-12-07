/*
TABLE: fed_meta_cot_db

PURPOSE:
Stores CFTC Commitments of Traders / market-positioning evidence and
FedMeta COT-specific enrichment.

RAW FIELDS:
Inserted by scraper. Do not alter after insertion.

ENRICHMENT FIELDS:
FedMeta AI may update derived positioning fields, summaries, macro direction,
risk levels, sector context, evidence strength, notes, record_status,
processed_at, and updated_at.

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

CREATE TABLE IF NOT EXISTS fed_meta_cot_db (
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

    report_date DATE NOT NULL,
    report_type VARCHAR(50),
    market_code VARCHAR(100),
    market_name VARCHAR(255) NOT NULL,
    exchange_name VARCHAR(255),

    asset_class VARCHAR(100),
    sector_name VARCHAR(100),

    ticker VARCHAR(10),
    ticker_resolution_status VARCHAR(20) NOT NULL DEFAULT 'NOT_APPLICABLE',

    open_interest BIGINT,

    asset_mgr_long BIGINT,
    asset_mgr_short BIGINT,
    leveraged_long BIGINT,
    leveraged_short BIGINT,
    dealer_long BIGINT,
    dealer_short BIGINT,
    non_commercial_long BIGINT,
    non_commercial_short BIGINT,
    commercial_long BIGINT,
    commercial_short BIGINT,

    nonreportable_long BIGINT,
    nonreportable_short BIGINT,

    asset_mgr_spread BIGINT,
    leveraged_spread BIGINT,
    non_commercial_spread BIGINT,

    change_in_open_interest BIGINT,
    change_in_asset_mgr_long BIGINT,
    change_in_asset_mgr_short BIGINT,
    change_in_leveraged_long BIGINT,
    change_in_leveraged_short BIGINT,
    change_in_non_commercial_long BIGINT,
    change_in_non_commercial_short BIGINT,

    net_asset_mgr_position BIGINT,
    net_leveraged_position BIGINT,
    net_non_commercial_position BIGINT,
    net_commercial_position BIGINT,

    positioning_direction VARCHAR(20),
    positioning_extreme_level VARCHAR(20),
    reversal_risk_level VARCHAR(20),
    macro_direction VARCHAR(20),

    sector_theme TEXT[] NOT NULL DEFAULT '{}',
    related_tickers TEXT[] NOT NULL DEFAULT '{}',

    event_summary TEXT,
    verified_facts TEXT,
    interpretation TEXT,
    unknowns_or_caveats TEXT,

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

    CONSTRAINT fed_meta_cot_db_record_status_check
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

    CONSTRAINT fed_meta_cot_db_scrape_origin_check
        CHECK (
            scrape_origin IN (
                'HOURLY',
                'DEC_SCRAPE'
            )
        ),

    CONSTRAINT fed_meta_cot_db_dec_origin_check
        CHECK (
            (scrape_origin = 'HOURLY' AND dec_id IS NULL)
            OR
            (scrape_origin = 'DEC_SCRAPE' AND dec_id IS NOT NULL)
        ),

    CONSTRAINT fed_meta_cot_db_ticker_resolution_status_check
        CHECK (
            ticker_resolution_status IN (
                'RESOLVED',
                'UNRESOLVED',
                'UNCERTAIN',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT fed_meta_cot_db_open_interest_check
        CHECK (
            open_interest IS NULL
            OR open_interest >= 0
        ),

    CONSTRAINT fed_meta_cot_db_asset_mgr_long_check
        CHECK (
            asset_mgr_long IS NULL
            OR asset_mgr_long >= 0
        ),

    CONSTRAINT fed_meta_cot_db_asset_mgr_short_check
        CHECK (
            asset_mgr_short IS NULL
            OR asset_mgr_short >= 0
        ),

    CONSTRAINT fed_meta_cot_db_leveraged_long_check
        CHECK (
            leveraged_long IS NULL
            OR leveraged_long >= 0
        ),

    CONSTRAINT fed_meta_cot_db_leveraged_short_check
        CHECK (
            leveraged_short IS NULL
            OR leveraged_short >= 0
        ),

    CONSTRAINT fed_meta_cot_db_dealer_long_check
        CHECK (
            dealer_long IS NULL
            OR dealer_long >= 0
        ),

    CONSTRAINT fed_meta_cot_db_dealer_short_check
        CHECK (
            dealer_short IS NULL
            OR dealer_short >= 0
        ),

    CONSTRAINT fed_meta_cot_db_non_commercial_long_check
        CHECK (
            non_commercial_long IS NULL
            OR non_commercial_long >= 0
        ),

    CONSTRAINT fed_meta_cot_db_non_commercial_short_check
        CHECK (
            non_commercial_short IS NULL
            OR non_commercial_short >= 0
        ),

    CONSTRAINT fed_meta_cot_db_commercial_long_check
        CHECK (
            commercial_long IS NULL
            OR commercial_long >= 0
        ),

    CONSTRAINT fed_meta_cot_db_commercial_short_check
        CHECK (
            commercial_short IS NULL
            OR commercial_short >= 0
        ),

    CONSTRAINT fed_meta_cot_db_nonreportable_long_check
        CHECK (
            nonreportable_long IS NULL
            OR nonreportable_long >= 0
        ),

    CONSTRAINT fed_meta_cot_db_nonreportable_short_check
        CHECK (
            nonreportable_short IS NULL
            OR nonreportable_short >= 0
        ),

    CONSTRAINT fed_meta_cot_db_positioning_direction_check
        CHECK (
            positioning_direction IS NULL
            OR positioning_direction IN (
                'NET_LONG',
                'NET_SHORT',
                'INCREASING_LONG',
                'INCREASING_SHORT',
                'DECREASING_LONG',
                'DECREASING_SHORT',
                'NEUTRAL',
                'MIXED',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT fed_meta_cot_db_positioning_extreme_level_check
        CHECK (
            positioning_extreme_level IS NULL
            OR positioning_extreme_level IN (
                'EXTREME_LONG',
                'HIGH_LONG',
                'MODERATE_LONG',
                'NEUTRAL',
                'MODERATE_SHORT',
                'HIGH_SHORT',
                'EXTREME_SHORT',
                'UNKNOWN',
                'INSUFFICIENT_DATA'
            )
        ),

    CONSTRAINT fed_meta_cot_db_reversal_risk_level_check
        CHECK (
            reversal_risk_level IS NULL
            OR reversal_risk_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'UNKNOWN',
                'INSUFFICIENT_DATA'
            )
        ),

    CONSTRAINT fed_meta_cot_db_macro_direction_check
        CHECK (
            macro_direction IS NULL
            OR macro_direction IN (
                'RISK_ON',
                'RISK_OFF',
                'TRANSITIONAL',
                'MIXED',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT fed_meta_cot_db_evidence_strength_check
        CHECK (
            evidence_strength IS NULL
            OR evidence_strength IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT fed_meta_cot_db_urgency_check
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

    CONSTRAINT fed_meta_cot_db_confidence_level_check
        CHECK (
            confidence_level IS NULL
            OR confidence_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT fed_meta_cot_db_report_deduplication
        UNIQUE (report_date, market_name, report_type)
);

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_run_id
    ON fed_meta_cot_db (run_id);

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_fed_meta_id
    ON fed_meta_cot_db (fed_meta_id)
    WHERE fed_meta_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_dec_id
    ON fed_meta_cot_db (dec_id)
    WHERE dec_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_scraped_at
    ON fed_meta_cot_db (scraped_at DESC);

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_report_date
    ON fed_meta_cot_db (report_date DESC);

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_market_name
    ON fed_meta_cot_db (market_name);

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_market_code
    ON fed_meta_cot_db (market_code)
    WHERE market_code IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_sector_name
    ON fed_meta_cot_db (sector_name)
    WHERE sector_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_ticker
    ON fed_meta_cot_db (ticker)
    WHERE ticker IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_record_status
    ON fed_meta_cot_db (record_status);

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_scrape_origin
    ON fed_meta_cot_db (scrape_origin);

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_macro_direction
    ON fed_meta_cot_db (macro_direction)
    WHERE macro_direction IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_raw_payload_gin
    ON fed_meta_cot_db
    USING GIN (raw_payload);

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_sector_theme_gin
    ON fed_meta_cot_db
    USING GIN (sector_theme);

CREATE INDEX IF NOT EXISTS idx_fed_meta_cot_db_related_tickers_gin
    ON fed_meta_cot_db
    USING GIN (related_tickers);
