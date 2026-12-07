/*
TABLE: fed_meta_db

PURPOSE:
FedMeta's master working and analysis table.

This table can represent:
- A significant SEC filing finding.
- A significant COT / macro positioning finding.
- A significant USASpending award/action finding.
- A FedMeta-created cross-source analysis connecting SEC, COT, USAS,
  agency, company, sector, market, or macro evidence.

SOURCE REFERENCES:
source_record_references JSONB may reference related child-table records.

Example:
{
  "fed_meta_sec_db_ids": [12, 13],
  "fed_meta_cot_db_ids": [4],
  "fed_meta_usas_db_ids": [20, 21],
  "external_references": [
    {
      "type": "SEC_ACCESSION",
      "value": "0000000000-26-000001"
    }
  ]
}

RAW FIELDS:
Inserted by scraper/workflow. Do not alter after insertion.

ENRICHMENT FIELDS:
FedMeta AI may update summaries, facts, interpretation, direction, materiality,
timing, risk flags, evidence strength, notes, record_status, processed_at,
and updated_at.

DEC RULE:
Hourly scrape:
    scrape_origin = 'HOURLY'
    dec_id = NULL

DEC-directed scrape:
    scrape_origin = 'DEC_SCRAPE'
    dec_id = related directed_event_catalysts.dec_id
*/

CREATE TABLE IF NOT EXISTS fed_meta_db (
    id BIGSERIAL PRIMARY KEY,

    run_id UUID NOT NULL
        REFERENCES runs(run_id)
        ON DELETE RESTRICT,

    dec_id BIGINT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ,

    record_status VARCHAR(30) NOT NULL DEFAULT 'NEW',
    scrape_origin VARCHAR(20) NOT NULL DEFAULT 'HOURLY',

    source_type VARCHAR(30) NOT NULL,
    source_name VARCHAR(255),
    source_url TEXT,
    source_external_id VARCHAR(255),

    source_published_at TIMESTAMPTZ,
    event_date TIMESTAMPTZ,

    entity_name VARCHAR(255) NOT NULL,
    entity_type VARCHAR(30),

    ticker VARCHAR(10),
    ticker_resolution_status VARCHAR(20) NOT NULL DEFAULT 'UNRESOLVED',

    cik VARCHAR(10),

    related_entities TEXT[] NOT NULL DEFAULT '{}',
    related_tickers TEXT[] NOT NULL DEFAULT '{}',
    sector_theme TEXT[] NOT NULL DEFAULT '{}',

    source_record_references JSONB NOT NULL DEFAULT '{}'::JSONB,
    evidence_links TEXT[] NOT NULL DEFAULT '{}',

    action_type VARCHAR(50),
    action_summary TEXT,
    event_summary TEXT,

    verified_facts TEXT,
    interpretation TEXT,
    unknowns_or_caveats TEXT,

    government_agency VARCHAR(255),
    recipient_name VARCHAR(255),

    award_amount NUMERIC(18, 2),
    cot_market_name VARCHAR(255),

    money_flow_direction VARCHAR(20),
    macro_direction VARCHAR(20),
    fed_direction VARCHAR(20),

    materiality_level VARCHAR(20),
    catalyst_relevance VARCHAR(20),
    urgency VARCHAR(20),

    risk_flags TEXT[] NOT NULL DEFAULT '{}',
    caution_tags TEXT[] NOT NULL DEFAULT '{}',

    evidence_strength VARCHAR(20),
    confidence_level VARCHAR(20),

    analysis_version VARCHAR(100),
    analysis_notes TEXT,

    raw_payload JSONB NOT NULL DEFAULT '{}'::JSONB,

    CONSTRAINT fed_meta_db_record_status_check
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

    CONSTRAINT fed_meta_db_scrape_origin_check
        CHECK (
            scrape_origin IN (
                'HOURLY',
                'DEC_SCRAPE'
            )
        ),

    CONSTRAINT fed_meta_db_dec_origin_check
        CHECK (
            (scrape_origin = 'HOURLY' AND dec_id IS NULL)
            OR
            (scrape_origin = 'DEC_SCRAPE' AND dec_id IS NOT NULL)
        ),

    CONSTRAINT fed_meta_db_source_type_check
        CHECK (
            source_type IN (
                'SEC',
                'COT',
                'USAS',
                'CROSS_SOURCE_ANALYSIS',
                'FEDERAL_AGENCY',
                'MACRO',
                'MARKET_DATA',
                'OTHER'
            )
        ),

    CONSTRAINT fed_meta_db_entity_type_check
        CHECK (
            entity_type IS NULL
            OR entity_type IN (
                'COMPANY',
                'GOVERNMENT_AGENCY',
                'FUND',
                'ASSET_CLASS',
                'MARKET',
                'SECTOR',
                'COUNTRY',
                'GROUP',
                'INDEX',
                'ETF',
                'COMMODITY',
                'OTHER',
                'UNKNOWN'
            )
        ),

    CONSTRAINT fed_meta_db_ticker_resolution_status_check
        CHECK (
            ticker_resolution_status IN (
                'RESOLVED',
                'UNRESOLVED',
                'UNCERTAIN',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT fed_meta_db_action_type_check
        CHECK (
            action_type IS NULL
            OR action_type IN (
                'SEC_FILING',
                'SEC_MATERIAL_EVENT',
                'SEC_FINANCIAL_DISCLOSURE',
                'SEC_SHARE_ISSUANCE',
                'SEC_DEBT_EVENT',
                'SEC_MERGER_ACQUISITION',
                'SEC_LEGAL_REGULATORY',
                'COT_POSITIONING',
                'COT_OPEN_INTEREST',
                'COT_MARKET_SHIFT',
                'USAS_AWARD',
                'USAS_OBLIGATION',
                'USAS_MODIFICATION',
                'USAS_CANCELLATION',
                'USAS_TERMINATION',
                'AGENCY_ACTION',
                'LEGISLATIVE_EVENT',
                'MACRO_EVENT',
                'CROSS_SOURCE_FINDING',
                'OTHER'
            )
        ),

    CONSTRAINT fed_meta_db_award_amount_check
        CHECK (
            award_amount IS NULL
            OR award_amount >= 0
        ),

    CONSTRAINT fed_meta_db_money_flow_direction_check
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

    CONSTRAINT fed_meta_db_macro_direction_check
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

    CONSTRAINT fed_meta_db_fed_direction_check
        CHECK (
            fed_direction IS NULL
            OR fed_direction IN (
                'BULLISH',
                'BEARISH',
                'NEUTRAL',
                'MIXED',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT fed_meta_db_materiality_level_check
        CHECK (
            materiality_level IS NULL
            OR materiality_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'UNKNOWN'
            )
        ),

    CONSTRAINT fed_meta_db_catalyst_relevance_check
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

    CONSTRAINT fed_meta_db_urgency_check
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

    CONSTRAINT fed_meta_db_evidence_strength_check
        CHECK (
            evidence_strength IS NULL
            OR evidence_strength IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT fed_meta_db_confidence_level_check
        CHECK (
            confidence_level IS NULL
            OR confidence_level IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        )
);

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_run_id
    ON fed_meta_db (run_id);

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_created_at
    ON fed_meta_db (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_event_date
    ON fed_meta_db (event_date DESC)
    WHERE event_date IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_ticker
    ON fed_meta_db (ticker)
    WHERE ticker IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_entity_name
    ON fed_meta_db (entity_name);

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_cik
    ON fed_meta_db (cik)
    WHERE cik IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_source_type
    ON fed_meta_db (source_type);

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_action_type
    ON fed_meta_db (action_type)
    WHERE action_type IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_record_status
    ON fed_meta_db (record_status);

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_scrape_origin
    ON fed_meta_db (scrape_origin);

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_dec_id
    ON fed_meta_db (dec_id)
    WHERE dec_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_government_agency
    ON fed_meta_db (government_agency)
    WHERE government_agency IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_recipient_name
    ON fed_meta_db (recipient_name)
    WHERE recipient_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_cot_market_name
    ON fed_meta_db (cot_market_name)
    WHERE cot_market_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_raw_payload_gin
    ON fed_meta_db
    USING GIN (raw_payload);

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_source_record_references_gin
    ON fed_meta_db
    USING GIN (source_record_references);

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_related_tickers_gin
    ON fed_meta_db
    USING GIN (related_tickers);

CREATE INDEX IF NOT EXISTS idx_fed_meta_db_sector_theme_gin
    ON fed_meta_db
    USING GIN (sector_theme);
