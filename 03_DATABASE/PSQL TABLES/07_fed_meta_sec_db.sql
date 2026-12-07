/*
TABLE: fed_meta_sec_db

PURPOSE:
Stores SEC filing evidence and FedMeta SEC-specific enrichment.

RAW FIELDS:
Inserted by scraper. Do not alter after insertion.

ENRICHMENT FIELDS:
FedMeta AI may update summaries, flags, event classifications, direction,
materiality, risk/catalyst fields, evidence strength, notes, record_status,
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

CREATE TABLE IF NOT EXISTS fed_meta_sec_db (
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

    cik VARCHAR(10) NOT NULL,
    ticker VARCHAR(10),
    ticker_resolution_status VARCHAR(20) NOT NULL DEFAULT 'UNRESOLVED',

    company_name VARCHAR(255),
    filer_name VARCHAR(255),

    accession_number VARCHAR(50) NOT NULL,
    form_type VARCHAR(30) NOT NULL,

    filing_date DATE NOT NULL,
    filing_period_end_date DATE,

    filing_url TEXT,
    local_file_path TEXT,

    filing_title TEXT,
    filing_summary TEXT,
    filing_text_excerpt TEXT,

    event_category VARCHAR(40),
    event_subcategory VARCHAR(100),

    is_material_event BOOLEAN,
    is_amendment BOOLEAN NOT NULL DEFAULT FALSE,
    is_late_filing BOOLEAN NOT NULL DEFAULT FALSE,

    flag_summary TEXT,
    flag_details TEXT,
    flag_tags TEXT[] NOT NULL DEFAULT '{}',

    verified_facts TEXT,
    interpretation TEXT,
    unknowns_or_caveats TEXT,

    money_flow_direction VARCHAR(20),
    sec_direction VARCHAR(20),
    materiality_level VARCHAR(20),
    catalyst_relevance VARCHAR(20),

    revenue_concentration_change VARCHAR(20),
    guidance_direction VARCHAR(20),
    debt_facility_action VARCHAR(30),
    acquisition_or_merger_signal VARCHAR(30),
    institutional_ownership_direction VARCHAR(30),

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

    CONSTRAINT fed_meta_sec_db_cik_check
        CHECK (cik ~ '^[0-9]{1,10}$'),

    CONSTRAINT fed_meta_sec_db_record_status_check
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

    CONSTRAINT fed_meta_sec_db_scrape_origin_check
        CHECK (
            scrape_origin IN (
                'HOURLY',
                'DEC_SCRAPE'
            )
        ),

    CONSTRAINT fed_meta_sec_db_dec_origin_check
        CHECK (
            (scrape_origin = 'HOURLY' AND dec_id IS NULL)
            OR
            (scrape_origin = 'DEC_SCRAPE' AND dec_id IS NOT NULL)
        ),

    CONSTRAINT fed_meta_sec_db_ticker_resolution_status_check
        CHECK (
            ticker_resolution_status IN (
                'RESOLVED',
                'UNRESOLVED',
                'UNCERTAIN',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT fed_meta_sec_db_event_category_check
        CHECK (
            event_category IS NULL
            OR event_category IN (
                'ACQUISITION',
                'MERGER',
                'DIVESTITURE',
                'DEBT_FACILITY_CHANGE',
                'EQUITY_OFFERING',
                'SHARE_REPURCHASE',
                'EXECUTIVE_CHANGE',
                'NEW_CONTRACT',
                'GUIDANCE_UPDATE',
                'EARNINGS_EVENT',
                'REVENUE_CONCENTRATION_CHANGE',
                'RISK_FACTOR_CHANGE',
                'GOVERNMENT_CUSTOMER_DISCLOSURE',
                'INSTITUTIONAL_OWNERSHIP_CHANGE',
                'LEGAL_OR_REGULATORY_EVENT',
                'BANKRUPTCY_RESTRUCTURING',
                'OTHER_MATERIAL_EVENT',
                'NO_MATERIAL_EVENT',
                'UNRESOLVED'
            )
        ),

    CONSTRAINT fed_meta_sec_db_money_flow_direction_check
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

    CONSTRAINT fed_meta_sec_db_sec_direction_check
        CHECK (
            sec_direction IS NULL
            OR sec_direction IN (
                'BULLISH',
                'BEARISH',
                'NEUTRAL',
                'MIXED',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT fed_meta_sec_db_materiality_level_check
        CHECK (
            materiality_level IS NULL
            OR materiality_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'UNKNOWN'
            )
        ),

    CONSTRAINT fed_meta_sec_db_catalyst_relevance_check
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

    CONSTRAINT fed_meta_sec_db_revenue_concentration_change_check
        CHECK (
            revenue_concentration_change IS NULL
            OR revenue_concentration_change IN (
                'INCREASED',
                'DECREASED',
                'UNCHANGED',
                'UNCLEAR',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT fed_meta_sec_db_guidance_direction_check
        CHECK (
            guidance_direction IS NULL
            OR guidance_direction IN (
                'RAISED',
                'LOWERED',
                'REITERATED',
                'WITHDRAWN',
                'NOT_PROVIDED',
                'UNCLEAR'
            )
        ),

    CONSTRAINT fed_meta_sec_db_debt_facility_action_check
        CHECK (
            debt_facility_action IS NULL
            OR debt_facility_action IN (
                'NEW_FACILITY',
                'EXPANDED',
                'REDUCED',
                'REFINANCED',
                'REPAID',
                'DEFAULTED',
                'COVENANT_ISSUE',
                'TERMINATED',
                'NONE',
                'UNCLEAR'
            )
        ),

    CONSTRAINT fed_meta_sec_db_acquisition_or_merger_signal_check
        CHECK (
            acquisition_or_merger_signal IS NULL
            OR acquisition_or_merger_signal IN (
                'CONFIRMED_ACQUISITION',
                'CONFIRMED_MERGER',
                'CONFIRMED_DIVESTITURE',
                'POSSIBLE_SIGNAL',
                'NO_SIGNAL',
                'UNCLEAR'
            )
        ),

    CONSTRAINT fed_meta_sec_db_institutional_ownership_direction_check
        CHECK (
            institutional_ownership_direction IS NULL
            OR institutional_ownership_direction IN (
                'INCREASING',
                'DECREASING',
                'MIXED',
                'UNCHANGED',
                'UNCLEAR',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT fed_meta_sec_db_evidence_strength_check
        CHECK (
            evidence_strength IS NULL
            OR evidence_strength IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT fed_meta_sec_db_urgency_check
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

    CONSTRAINT fed_meta_sec_db_confidence_level_check
        CHECK (
            confidence_level IS NULL
            OR confidence_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT fed_meta_sec_db_accession_number_unique
        UNIQUE (accession_number)
);

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_run_id
    ON fed_meta_sec_db (run_id);

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_fed_meta_id
    ON fed_meta_sec_db (fed_meta_id)
    WHERE fed_meta_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_dec_id
    ON fed_meta_sec_db (dec_id)
    WHERE dec_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_scraped_at
    ON fed_meta_sec_db (scraped_at DESC);

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_cik
    ON fed_meta_sec_db (cik);

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_ticker
    ON fed_meta_sec_db (ticker)
    WHERE ticker IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_company_name
    ON fed_meta_sec_db (company_name)
    WHERE company_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_form_type
    ON fed_meta_sec_db (form_type);

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_filing_date
    ON fed_meta_sec_db (filing_date DESC);

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_event_category
    ON fed_meta_sec_db (event_category)
    WHERE event_category IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_record_status
    ON fed_meta_sec_db (record_status);

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_scrape_origin
    ON fed_meta_sec_db (scrape_origin);

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_raw_payload_gin
    ON fed_meta_sec_db
    USING GIN (raw_payload);

CREATE INDEX IF NOT EXISTS idx_fed_meta_sec_db_flag_tags_gin
    ON fed_meta_sec_db
    USING GIN (flag_tags);
