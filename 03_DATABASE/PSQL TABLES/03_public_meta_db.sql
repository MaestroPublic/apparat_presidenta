/*
TABLE: public_meta_db

PURPOSE:
Stores PublicMeta raw public-information evidence plus PublicMeta enrichment.

RAW FIELDS:
Inserted by scraper. Do not alter after insertion.

ENRICHMENT FIELDS:
PublicMeta AI may update classifications, summaries, directions, credibility,
risk, evidence strength, notes, record_status, processed_at, and updated_at.

DEC RULE:
Hourly scrape:
    scrape_origin = 'HOURLY'
    dec_id = NULL

DEC-directed scrape:
    scrape_origin = 'DEC_SCRAPE'
    dec_id = related directed_event_catalysts.dec_id
*/

CREATE TABLE IF NOT EXISTS public_meta_db (
    id BIGSERIAL PRIMARY KEY,

    run_id UUID NOT NULL
        REFERENCES runs(run_id)
        ON DELETE RESTRICT,

    scraped_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ,

    record_status VARCHAR(30) NOT NULL DEFAULT 'NEW',

    scrape_origin VARCHAR(20) NOT NULL DEFAULT 'HOURLY',
    dec_id BIGINT,

    platform VARCHAR(100) NOT NULL,
    source_type VARCHAR(30) NOT NULL,
    source_external_id VARCHAR(255),

    source_url TEXT NOT NULL,
    source_publisher VARCHAR(255),

    author_name VARCHAR(255),
    author_handle VARCHAR(255),

    post_date TIMESTAMPTZ,

    ticker VARCHAR(10),
    entity_name VARCHAR(255),

    sector_theme TEXT[] NOT NULL DEFAULT '{}',
    narrative_theme TEXT[] NOT NULL DEFAULT '{}',

    post_quote TEXT NOT NULL,
    additional_quote TEXT,

    evidence_links TEXT[] NOT NULL DEFAULT '{}',
    platform_responses JSONB NOT NULL DEFAULT '{}'::JSONB,

    pr_comments_count INTEGER,
    pr_response_direction VARCHAR(30),
    pr_summary TEXT,

    platform_distribution_status VARCHAR(30),
    content_freshness_status VARCHAR(30),
    content_classification VARCHAR(30),

    post_summary TEXT,

    author_credibility VARCHAR(20),
    post_credibility VARCHAR(20),

    ticker_resolution_status VARCHAR(20) NOT NULL DEFAULT 'UNRESOLVED',

    impact_direction VARCHAR(20),
    public_sentiment_direction VARCHAR(20),
    attention_state VARCHAR(20),

    retail_herd_risk VARCHAR(20),
    manipulation_risk VARCHAR(20),

    evidence_strength VARCHAR(20),
    urgency VARCHAR(20),

    analyst_consensus_direction VARCHAR(20),
    analyst_firm VARCHAR(255),
    analyst_name VARCHAR(255),
    analyst_action VARCHAR(100),
    analyst_price_target NUMERIC(14, 2),
    analyst_action_date TIMESTAMPTZ,

    analysis_version VARCHAR(100),
    analysis_notes TEXT,

    raw_payload JSONB NOT NULL DEFAULT '{}'::JSONB,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT public_meta_db_record_status_check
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

    CONSTRAINT public_meta_db_scrape_origin_check
        CHECK (
            scrape_origin IN (
                'HOURLY',
                'DEC_SCRAPE'
            )
        ),

    CONSTRAINT public_meta_db_dec_origin_check
        CHECK (
            (scrape_origin = 'HOURLY' AND dec_id IS NULL)
            OR
            (scrape_origin = 'DEC_SCRAPE' AND dec_id IS NOT NULL)
        ),

    CONSTRAINT public_meta_db_source_type_check
        CHECK (
            source_type IN (
                'SOCIAL_POST',
                'NEWS_ARTICLE',
                'PRESS_RELEASE',
                'ANALYST_NOTE',
                'FORUM_POST',
                'COMMUNITY_POST',
                'BLOG_POST',
                'VIDEO_POST',
                'PODCAST',
                'OTHER'
            )
        ),

    CONSTRAINT public_meta_db_ticker_resolution_status_check
        CHECK (
            ticker_resolution_status IN (
                'RESOLVED',
                'UNRESOLVED',
                'UNCERTAIN',
                'NOT_APPLICABLE'
            )
        ),

    CONSTRAINT public_meta_db_pr_comments_count_check
        CHECK (
            pr_comments_count IS NULL
            OR pr_comments_count >= 0
        ),

    CONSTRAINT public_meta_db_pr_response_direction_check
        CHECK (
            pr_response_direction IS NULL
            OR pr_response_direction IN (
                'POSITIVE',
                'NEGATIVE',
                'MIXED',
                'NEUTRAL',
                'INSUFFICIENT_DATA'
            )
        ),

    CONSTRAINT public_meta_db_platform_distribution_status_check
        CHECK (
            platform_distribution_status IS NULL
            OR platform_distribution_status IN (
                'NICHE',
                'CONCENTRATED',
                'BROADENING',
                'DIFFUSE',
                'CROSS_PLATFORM',
                'UNKNOWN',
                'INSUFFICIENT_DATA'
            )
        ),

    CONSTRAINT public_meta_db_content_freshness_status_check
        CHECK (
            content_freshness_status IS NULL
            OR content_freshness_status IN (
                'FRESH',
                'RECENT',
                'AGING',
                'STALE',
                'UNKNOWN'
            )
        ),

    CONSTRAINT public_meta_db_content_classification_check
        CHECK (
            content_classification IS NULL
            OR content_classification IN (
                'NEWS',
                'OPINION',
                'RUMOR',
                'ANALYSIS',
                'PROMOTION',
                'DISCLOSURE',
                'EARNINGS_REACTION',
                'MARKET_COMMENTARY',
                'OTHER',
                'UNKNOWN'
            )
        ),

    CONSTRAINT public_meta_db_impact_direction_check
        CHECK (
            impact_direction IS NULL
            OR impact_direction IN (
                'BULLISH',
                'BEARISH',
                'NEUTRAL',
                'MIXED',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT public_meta_db_public_sentiment_direction_check
        CHECK (
            public_sentiment_direction IS NULL
            OR public_sentiment_direction IN (
                'BULLISH',
                'BEARISH',
                'NEUTRAL',
                'MIXED',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT public_meta_db_attention_state_check
        CHECK (
            attention_state IS NULL
            OR attention_state IN (
                'EMERGING',
                'ACCELERATING',
                'BROADENING',
                'CROWDED',
                'FADING',
                'STABLE',
                'UNKNOWN'
            )
        ),

    CONSTRAINT public_meta_db_retail_herd_risk_check
        CHECK (
            retail_herd_risk IS NULL
            OR retail_herd_risk IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'UNKNOWN'
            )
        ),

    CONSTRAINT public_meta_db_manipulation_risk_check
        CHECK (
            manipulation_risk IS NULL
            OR manipulation_risk IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'UNKNOWN'
            )
        ),

    CONSTRAINT public_meta_db_evidence_strength_check
        CHECK (
            evidence_strength IS NULL
            OR evidence_strength IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'INSUFFICIENT'
            )
        ),

    CONSTRAINT public_meta_db_urgency_check
        CHECK (
            urgency IS NULL
            OR urgency IN (
                'HIGH',
                'MEDIUM',
                'LOW',
                'NONE',
                'UNKNOWN'
            )
        ),

    CONSTRAINT public_meta_db_analyst_consensus_direction_check
        CHECK (
            analyst_consensus_direction IS NULL
            OR analyst_consensus_direction IN (
                'BULLISH',
                'BEARISH',
                'NEUTRAL',
                'MIXED',
                'UNCERTAIN'
            )
        ),

    CONSTRAINT public_meta_db_analyst_price_target_check
        CHECK (
            analyst_price_target IS NULL
            OR analyst_price_target >= 0
        ),

    CONSTRAINT public_meta_db_source_deduplication
        UNIQUE (run_id, source_url)
);

CREATE INDEX IF NOT EXISTS idx_public_meta_db_run_id
    ON public_meta_db (run_id);

CREATE INDEX IF NOT EXISTS idx_public_meta_db_scraped_at
    ON public_meta_db (scraped_at DESC);

CREATE INDEX IF NOT EXISTS idx_public_meta_db_post_date
    ON public_meta_db (post_date DESC)
    WHERE post_date IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_public_meta_db_ticker
    ON public_meta_db (ticker)
    WHERE ticker IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_public_meta_db_entity_name
    ON public_meta_db (entity_name)
    WHERE entity_name IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_public_meta_db_platform
    ON public_meta_db (platform);

CREATE INDEX IF NOT EXISTS idx_public_meta_db_source_type
    ON public_meta_db (source_type);

CREATE INDEX IF NOT EXISTS idx_public_meta_db_record_status
    ON public_meta_db (record_status);

CREATE INDEX IF NOT EXISTS idx_public_meta_db_scrape_origin
    ON public_meta_db (scrape_origin);

CREATE INDEX IF NOT EXISTS idx_public_meta_db_dec_id
    ON public_meta_db (dec_id)
    WHERE dec_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_public_meta_db_sentiment
    ON public_meta_db (public_sentiment_direction)
    WHERE public_sentiment_direction IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_public_meta_db_attention_state
    ON public_meta_db (attention_state)
    WHERE attention_state IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_public_meta_db_platform_responses_gin
    ON public_meta_db
    USING GIN (platform_responses);

CREATE INDEX IF NOT EXISTS idx_public_meta_db_raw_payload_gin
    ON public_meta_db
    USING GIN (raw_payload);

CREATE INDEX IF NOT EXISTS idx_public_meta_db_sector_theme_gin
    ON public_meta_db
    USING GIN (sector_theme);

CREATE INDEX IF NOT EXISTS idx_public_meta_db_narrative_theme_gin
    ON public_meta_db
    USING GIN (narrative_theme);
