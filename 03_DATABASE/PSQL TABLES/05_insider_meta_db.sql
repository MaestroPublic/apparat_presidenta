/*
TABLE: insider_meta_db

PURPOSE:
Stores InsiderMeta raw filing, ownership, governance, watchdog, and related
evidence plus InsiderMeta enrichment.

RAW FIELDS:
Inserted by scraper. Do not alter after insertion.

ENRICHMENT FIELDS:
InsiderMeta AI may update summaries, verified facts, interpretation, caveats,
tags, risk levels, confidence, evidence strength, notes, record_status,
processed_at, and updated_at.

DEC RULE:
Hourly scrape:
    scrape_origin = 'HOURLY'
    dec_id = NULL

DEC-directed scrape:
    scrape_origin = 'DEC_SCRAPE'
    dec_id = related directed_event_catalysts.dec_id
*/

CREATE TABLE IF NOT EXISTS insider_meta_db (
    id BIGSERIAL PRIMARY KEY,

    run_id UUID NOT NULL
        REFERENCES runs(run_id)
        ON DELETE RESTRICT,

    dec_id BIGINT,

    scraped_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ,

    record_status VARCHAR(30) NOT NULL DEFAULT 'NEW',
    scrape_origin VARCHAR(20) NOT NULL DEFAULT 'HOURLY',

    source_type VARCHAR(30) NOT NULL,
    source_external_id VARCHAR(255),
    source_url TEXT NOT NULL,
    source_publisher VARCHAR(255),

    source_published_at TIMESTAMPTZ,
    source_credibility VARCHAR(20),

    filing_id VARCHAR(255),
    filing_type VARCHAR(50),
    filing_url TEXT,
    filing_date DATE,

    transaction_date DATE,
    event_date DATE,

    ticker VARCHAR(10),
    ticker_resolution_status VARCHAR(20) NOT NULL DEFAULT 'UNRESOLVED',

    company_name VARCHAR(255),
    entity_name VARCHAR(255),

    person_name VARCHAR(255),
    person_or_entity_type VARCHAR(30),
    insider_role VARCHAR(255),
    relationship_to_company TEXT,

    event_category VARCHAR(40) NOT NULL DEFAULT 'UNRESOLVED',

    transaction_type VARCHAR(40),
    transaction_code VARCHAR(20),
    security_title VARCHAR(255),

    transaction_shares NUMERIC(20, 4),
    transaction_price_per_share NUMERIC(20, 6),
    transaction_value NUMERIC(20, 2),

    shares_owned_after NUMERIC(20, 4),
    ownership_percent_before NUMERIC(9, 4),
    ownership_percent_after NUMERIC(9, 4),

    is_direct_ownership BOOLEAN,
    is_indirect_ownership BOOLEAN,

    is_purchase BOOLEAN,
    is_sale BOOLEAN,
    is_option_exercise BOOLEAN,
    is_planned_sale BOOLEAN,
    is_10b5_1_plan BOOLEAN,
    is_compensation_related BOOLEAN,
    is_gift_transfer BOOLEAN,
    is_automatic_transaction BOOLEAN,

    event_summary TEXT,
    verified_facts TEXT,
    interpretation TEXT,
    unknowns_or_caveats TEXT,

    connection_tags TEXT[] NOT NULL DEFAULT '{}',
    caution_tags TEXT[] NOT NULL DEFAULT '{}',
    related_entities TEXT[] NOT NULL DEFAULT '{}',
    evidence_links TEXT[] NOT NULL DEFAULT '{}',

    source_row_references BIGINT[] NOT NULL DEFAULT '{}',

    materiality_level VARCHAR(20),
    historical_anomaly_level VARCHAR(20),
    ownership_change_significance VARCHAR(20),

    governance_risk_level VARCHAR(20),
    watchdog_risk_level VARCHAR(20),
    legal_regulatory_risk_level VARCHAR(20),

    connection_strength VARCHAR(20),
    evidence_strength VARCHAR(20),
    confidence_level VARCHAR(20),

    analysis_version VARCHAR(100),
    analysis_notes TEXT,

    raw_payload JSONB NOT NULL DEFAULT '{}'::JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT insider_meta_db_record_status_check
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

    CONSTRAINT insider_meta_db_scrape_origin_check
        CHECK (
            scrape_origin IN (
                'HOURLY',
                'DEC_SCRAPE'
            )
        ),

    CONSTRAINT insider_meta_db_dec_origin_check
        CHECK (
            (scrape_origin = 'HOURLY' AND dec_id IS NULL)
            OR
            (scrape_origin = 'DEC_SCRAPE' AND dec_id IS NOT NULL)
        ),

    CONSTRAINT insider_meta_db_source_type_check
        CHECK (
            source_type IN (
                'SEC_FILING',
                'REGULATORY_FILING',
                'ISSUER_DISCLOSURE',
                'INSTITUTIONAL_FILING',
                'NEWS_ARTICLE',
                'WATCHDOG_REPORT',
                'LEGAL_RECORD',
                'GOVERNANCE_RECORD',
                'OTHER'
            )
        ),

    CONSTRAINT insider_meta_db_source_credibility_check
        CHECK (
            source_credibility IS NULL
            OR source_credibility IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'UNVERIFIABLE'
            )
        ),

    CONSTRAINT insider_meta_db_ticker_resolution_status_check
        CHECK (
            ticker_resolution_status IN (
                'RESOLVED',
                'UNRESOLVED',
                'UNCERTAIN',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT insider_meta_db_person_or_entity_type_check
        CHECK (
            person_or_entity_type IS NULL
            OR person_or_entity_type IN (
                'OFFICER',
                'DIRECTOR',
                'TEN_PERCENT_OWNER',
                'EMPLOYEE',
                'INSTITUTION',
                'FUND',
                'TRUST',
                'FAMILY_MEMBER',
                'ENTITY',
                'GOVERNMENT_OFFICIAL',
                'OTHER',
                'UNKNOWN'
            )
        ),

    CONSTRAINT insider_meta_db_event_category_check
        CHECK (
            event_category IN (
                'INSIDER_TRANSACTION',
                'OWNERSHIP_CHANGE',
                'INSTITUTIONAL_HOLDING',
                'GOVERNANCE_EVENT',
                'WATCHDOG_EVENT',
                'LEGAL_EVENT',
                'REGULATORY_EVENT',
                'CONNECTION_EVENT',
                'DISCLOSURE_EVENT',
                'OTHER',
                'UNRESOLVED'
            )
        ),

    CONSTRAINT insider_meta_db_transaction_type_check
        CHECK (
            transaction_type IS NULL
            OR transaction_type IN (
                'PURCHASE',
                'SALE',
                'OPTION_EXERCISE',
                'OPTION_GRANT',
                'AWARD',
                'CONVERSION',
                'GIFT',
                'TRANSFER',
                'TAX_WITHHOLDING',
                'AUTOMATIC_TRANSACTION',
                'OTHER',
                'UNKNOWN'
            )
        ),

    CONSTRAINT insider_meta_db_transaction_shares_check
        CHECK (
            transaction_shares IS NULL
            OR transaction_shares >= 0
        ),

    CONSTRAINT insider_meta_db_transaction_price_check
        CHECK (
            transaction_price_per_share IS NULL
            OR transaction_price_per_share >= 0
        ),

    CONSTRAINT insider_meta_db_transaction_value_check
        CHECK (
            transaction_value IS NULL
            OR transaction_value >= 0
        ),

    CONSTRAINT insider_meta_db_shares_owned_after_check
        CHECK (
            shares_owned_after IS NULL
            OR shares_owned_after >= 0
        ),

    CONSTRAINT insider_meta_db_ownership_percent_before_check
        CHECK (
            ownership_percent_before IS NULL
            OR (
                ownership_percent_before >= 0
                AND ownership_percent_before <= 100
            )
        ),

    CONSTRAINT insider_meta_db_ownership_percent_after_check
        CHECK (
            ownership_percent_after IS NULL
            OR (
                ownership_percent_after >= 0
                AND ownership_percent_after <= 100
            )
        ),

    CONSTRAINT insider_meta_db_materiality_level_check
        CHECK (
            materiality_level IS NULL
            OR materiality_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'UNKNOWN'
            )
        ),

    CONSTRAINT insider_meta_db_historical_anomaly_level_check
        CHECK (
            historical_anomaly_level IS NULL
            OR historical_anomaly_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'NONE',
                'UNKNOWN',
                'INSUFFICIENT_DATA'
            )
        ),

    CONSTRAINT insider_meta_db_ownership_change_significance_check
        CHECK (
            ownership_change_significance IS NULL
            OR ownership_change_significance IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'NONE',
                'UNKNOWN',
                'INSUFFICIENT_DATA'
            )
        ),

    CONSTRAINT insider_meta_db_governance_risk_level_check
        CHECK (
            governance_risk_level IS NULL
            OR governance_risk_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'NONE',
                'UNKNOWN'
            )
        ),

    CONSTRAINT insider_meta_db_watchdog_risk_level_check
        CHECK (
            watchdog_risk_level IS NULL
            OR watchdog_risk_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'NONE',
                'UNKNOWN'
            )
        ),

    CONSTRAINT insider_meta_db_legal_regulatory_risk_level_check
        CHECK (
            legal_regulatory_risk_level IS NULL
            OR legal_regulatory_risk_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'NONE',
                'UNKNOWN'
            )
        ),

    CONSTRAINT insider_meta_db_connection_strength_check
        CHECK (
            connection_strength IS NULL
            OR connection_strength IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'NONE',
                'UNKNOWN',
                'UNVERIFIABLE'
            )
        ),

    CONSTRAINT insider_meta_db_evidence_strength_check
        CHECK (
            evidence_strength IS NULL
            OR evidence_strength IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT insider_meta_db_confidence_level_check
        CHECK (
            confidence_level IS NULL
            OR confidence_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT insider_meta_db_source_deduplication
        UNIQUE (run_id, source_url)
);

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_run_id
    ON insider_meta_db (run_id);

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_scraped_at
    ON insider_meta_db (scraped_at DESC);

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_ticker
    ON insider_meta_db (ticker)
    WHERE ticker IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_company_name
    ON insider_meta_db (company_name)
    WHERE company_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_entity_name
    ON insider_meta_db (entity_name)
    WHERE entity_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_person_name
    ON insider_meta_db (person_name)
    WHERE person_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_filing_id
    ON insider_meta_db (filing_id)
    WHERE filing_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_filing_date
    ON insider_meta_db (filing_date DESC)
    WHERE filing_date IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_transaction_date
    ON insider_meta_db (transaction_date DESC)
    WHERE transaction_date IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_event_category
    ON insider_meta_db (event_category);

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_record_status
    ON insider_meta_db (record_status);

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_scrape_origin
    ON insider_meta_db (scrape_origin);

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_dec_id
    ON insider_meta_db (dec_id)
    WHERE dec_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_transaction_type
    ON insider_meta_db (transaction_type)
    WHERE transaction_type IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_raw_payload_gin
    ON insider_meta_db
    USING GIN (raw_payload);

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_connection_tags_gin
    ON insider_meta_db
    USING GIN (connection_tags);

CREATE INDEX IF NOT EXISTS idx_insider_meta_db_related_entities_gin
    ON insider_meta_db
    USING GIN (related_entities);
