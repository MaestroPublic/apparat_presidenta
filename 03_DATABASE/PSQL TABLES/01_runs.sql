/*
TABLE: runs

PURPOSE:
One row per full Presidential Apparatus research run.
All run-scoped tables reference runs.run_id.

DataReports are stored in local/cloud storage, not in PostgreSQL.
*/

CREATE TABLE IF NOT EXISTS runs (
    run_id UUID PRIMARY KEY,

    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_activity_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,

    window_start TIMESTAMPTZ NOT NULL,
    window_end TIMESTAMPTZ NOT NULL,

    status VARCHAR(30) NOT NULL DEFAULT 'STARTED',
    report_coverage_status VARCHAR(40) NOT NULL DEFAULT 'WAITING',

    received_report_ais TEXT[] NOT NULL DEFAULT '{}',
    missing_or_unusable_report_ais TEXT[] NOT NULL DEFAULT '{}',

    degraded_reason TEXT,

    prompt_version VARCHAR(100),
    strategy_version VARCHAR(100),
    analysis_version VARCHAR(100),

    fedmeta_datareport_path TEXT,
    publicmeta_datareport_path TEXT,
    timelymeta_datareport_path TEXT,
    insidermeta_datareport_path TEXT,
    metaconsensus_datareport_path TEXT,

    final_outcome VARCHAR(40),

    rocketchat_delivery_attempted_at TIMESTAMPTZ,
    rocketchat_delivery_status VARCHAR(30),
    rocketchat_error TEXT,

    retry_count INTEGER NOT NULL DEFAULT 0,
    error_message TEXT,

    notes TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT runs_window_order_check
        CHECK (window_end > window_start),

    CONSTRAINT runs_retry_count_check
        CHECK (retry_count >= 0),

    CONSTRAINT runs_status_check
        CHECK (
            status IN (
                'STARTED',
                'WAITING_FOR_REPORTS',
                'RUNNING',
                'RESEARCHING',
                'SCORING',
                'TECHNICAL_ANALYSIS',
                'SIGNAL_READY',
                'COMPLETE',
                'DEGRADED',
                'INSUFFICIENT_DATA',
                'FAILED',
                'CANCELLED'
            )
        ),

    CONSTRAINT runs_report_coverage_status_check
        CHECK (
            report_coverage_status IN (
                'WAITING',
                'COMPLETE_4_OF_4',
                'DEGRADED_3_OF_4',
                'DEGRADED_2_OF_4',
                'INSUFFICIENT_DATA_4_OF_4',
                'INSUFFICIENT_DATA_PARTIAL',
                'FAILED_NO_USABLE_REPORTS'
            )
        ),

    CONSTRAINT runs_final_outcome_check
        CHECK (
            final_outcome IS NULL
            OR final_outcome IN (
                'SIGNALS_POSTED',
                'NO_SIGNALS_POSTED',
                'DEGRADED_SIGNALS_POSTED',
                'INSUFFICIENT_DATA_NOTICE_POSTED',
                'FAILURE_NOTICE_POSTED',
                'ROCKETCHAT_DELIVERY_FAILED'
            )
        ),

    CONSTRAINT runs_rocketchat_delivery_status_check
        CHECK (
            rocketchat_delivery_status IS NULL
            OR rocketchat_delivery_status IN (
                'PENDING',
                'SENT',
                'FAILED',
                'RETRYING'
            )
        )
);

CREATE INDEX IF NOT EXISTS idx_runs_started_at
    ON runs (started_at DESC);

CREATE INDEX IF NOT EXISTS idx_runs_last_activity_at
    ON runs (last_activity_at DESC);

CREATE INDEX IF NOT EXISTS idx_runs_status
    ON runs (status);

CREATE INDEX IF NOT EXISTS idx_runs_report_coverage_status
    ON runs (report_coverage_status);
