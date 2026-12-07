/*
FILE: 16_verify_schema.sql

PURPOSE:
Read-only verification for the Presidential Apparatus PostgreSQL schema.

This script does not create, alter, update, or delete anything.

Expected result:
All rows should show PASS.
*/

WITH expected_tables(table_name) AS (
    VALUES
        ('runs'),
        ('workflow_events'),
        ('public_meta_db'),
        ('timely_meta_db'),
        ('insider_meta_db'),
        ('fed_meta_db'),
        ('fed_meta_sec_db'),
        ('fed_meta_cot_db'),
        ('fed_meta_usas_db'),
        ('directed_event_catalysts'),
        ('candidacy_slate'),
        ('shared_brain')
)
SELECT
    'TABLE' AS check_type,
    table_name AS check_name,
    CASE
        WHEN to_regclass('public.' || table_name) IS NOT NULL THEN 'PASS'
        ELSE 'MISSING'
    END AS result
FROM expected_tables
ORDER BY check_type, check_name;

WITH expected_columns(table_name, column_name) AS (
    VALUES
        ('runs', 'run_id'),
        ('runs', 'status'),
        ('runs', 'report_coverage_status'),
        ('runs', 'updated_at'),

        ('workflow_events', 'event_id'),
        ('workflow_events', 'run_id'),
        ('workflow_events', 'event_type'),

        ('public_meta_db', 'run_id'),
        ('public_meta_db', 'dec_id'),
        ('public_meta_db', 'scrape_origin'),
        ('public_meta_db', 'record_status'),

        ('timely_meta_db', 'run_id'),
        ('timely_meta_db', 'dec_id'),
        ('timely_meta_db', 'scrape_origin'),
        ('timely_meta_db', 'record_status'),

        ('insider_meta_db', 'run_id'),
        ('insider_meta_db', 'dec_id'),
        ('insider_meta_db', 'scrape_origin'),
        ('insider_meta_db', 'record_status'),

        ('fed_meta_db', 'run_id'),
        ('fed_meta_db', 'dec_id'),
        ('fed_meta_db', 'scrape_origin'),
        ('fed_meta_db', 'source_record_references'),

        ('fed_meta_sec_db', 'run_id'),
        ('fed_meta_sec_db', 'dec_id'),
        ('fed_meta_sec_db', 'fed_meta_id'),

        ('fed_meta_cot_db', 'run_id'),
        ('fed_meta_cot_db', 'dec_id'),
        ('fed_meta_cot_db', 'fed_meta_id'),

        ('fed_meta_usas_db', 'run_id'),
        ('fed_meta_usas_db', 'dec_id'),
        ('fed_meta_usas_db', 'fed_meta_id'),

        ('directed_event_catalysts', 'dec_id'),
        ('directed_event_catalysts', 'run_id'),
        ('directed_event_catalysts', 'candidate_id'),
        ('directed_event_catalysts', 'assigned_ai'),
        ('directed_event_catalysts', 'status'),
        ('directed_event_catalysts', 'review_decision'),

        ('candidacy_slate', 'id'),
        ('candidacy_slate', 'run_id'),
        ('candidacy_slate', 'source_dec_ids'),
        ('candidacy_slate', 'stock_riser_score'),
        ('candidacy_slate', 'technical_analysis_output'),
        ('candidacy_slate', 'final_selection_status'),

        ('shared_brain', 'brain_id'),
        ('shared_brain', 'run_id'),
        ('shared_brain', 'source_ai'),
        ('shared_brain', 'evidence_references')
)
SELECT
    'COLUMN' AS check_type,
    table_name || '.' || column_name AS check_name,
    CASE
        WHEN EXISTS (
            SELECT 1
            FROM information_schema.columns
            WHERE table_schema = 'public'
              AND table_name = expected_columns.table_name
              AND column_name = expected_columns.column_name
        ) THEN 'PASS'
        ELSE 'MISSING'
    END AS result
FROM expected_columns
ORDER BY check_type, check_name;

WITH expected_foreign_keys(constraint_name) AS (
    VALUES
        ('directed_event_catalysts_candidate_id_fkey'),
        ('public_meta_db_dec_id_fkey'),
        ('timely_meta_db_dec_id_fkey'),
        ('insider_meta_db_dec_id_fkey'),
        ('fed_meta_db_dec_id_fkey'),
        ('fed_meta_sec_db_dec_id_fkey'),
        ('fed_meta_cot_db_dec_id_fkey'),
        ('fed_meta_usas_db_dec_id_fkey')
)
SELECT
    'FOREIGN_KEY' AS check_type,
    constraint_name AS check_name,
    CASE
        WHEN EXISTS (
            SELECT 1
            FROM pg_constraint
            WHERE conname = expected_foreign_keys.constraint_name
              AND contype = 'f'
        ) THEN 'PASS'
        ELSE 'MISSING'
    END AS result
FROM expected_foreign_keys
ORDER BY check_type, check_name;

WITH expected_triggers(trigger_name, table_name) AS (
    VALUES
        ('trg_runs_updated_at', 'runs'),
        ('trg_public_meta_db_updated_at', 'public_meta_db'),
        ('trg_timely_meta_db_updated_at', 'timely_meta_db'),
        ('trg_insider_meta_db_updated_at', 'insider_meta_db'),
        ('trg_fed_meta_db_updated_at', 'fed_meta_db'),
        ('trg_fed_meta_sec_db_updated_at', 'fed_meta_sec_db'),
        ('trg_fed_meta_cot_db_updated_at', 'fed_meta_cot_db'),
        ('trg_fed_meta_usas_db_updated_at', 'fed_meta_usas_db'),
        ('trg_directed_event_catalysts_updated_at', 'directed_event_catalysts'),
        ('trg_candidacy_slate_updated_at', 'candidacy_slate'),
        ('trg_shared_brain_updated_at', 'shared_brain')
)
SELECT
    'TRIGGER' AS check_type,
    table_name || '.' || trigger_name AS check_name,
    CASE
        WHEN EXISTS (
            SELECT 1
            FROM pg_trigger t
            JOIN pg_class c
                ON c.oid = t.tgrelid
            JOIN pg_namespace n
                ON n.oid = c.relnamespace
            WHERE t.tgname = expected_triggers.trigger_name
              AND c.relname = expected_triggers.table_name
              AND n.nspname = 'public'
              AND NOT t.tgisinternal
        ) THEN 'PASS'
        ELSE 'MISSING'
    END AS result
FROM expected_triggers
ORDER BY check_type, check_name;

SELECT
    'FUNCTION' AS check_type,
    'set_updated_at()' AS check_name,
    CASE
        WHEN EXISTS (
            SELECT 1
            FROM pg_proc p
            JOIN pg_namespace n
                ON n.oid = p.pronamespace
            WHERE p.proname = 'set_updated_at'
              AND n.nspname = 'public'
        ) THEN 'PASS'
        ELSE 'MISSING'
    END AS result;

SELECT
    'SUMMARY' AS check_type,
    'table_count' AS check_name,
    CASE
        WHEN COUNT(*) = 12 THEN 'PASS: 12 tables found'
        ELSE 'CHECK: ' || COUNT(*) || ' of 12 expected tables found'
    END AS result
FROM pg_tables
WHERE schemaname = 'public'
  AND tablename IN (
      'runs',
      'workflow_events',
      'public_meta_db',
      'timely_meta_db',
      'insider_meta_db',
      'fed_meta_db',
      'fed_meta_sec_db',
      'fed_meta_cot_db',
      'fed_meta_usas_db',
      'directed_event_catalysts',
      'candidacy_slate',
      'shared_brain'
  );
