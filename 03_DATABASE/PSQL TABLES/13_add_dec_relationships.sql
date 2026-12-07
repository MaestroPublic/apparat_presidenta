/*
FILE: 13_add_dec_relationships.sql

PURPOSE:
Connects:
- directed_event_catalysts.candidate_id
  to candidacy_slate.id

- every CashMeta source table dec_id
  to directed_event_catalysts.dec_id

Run after all 12 tables have been created.
*/

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'directed_event_catalysts_candidate_id_fkey'
    ) THEN
        ALTER TABLE directed_event_catalysts
        ADD CONSTRAINT directed_event_catalysts_candidate_id_fkey
        FOREIGN KEY (candidate_id)
        REFERENCES candidacy_slate(id)
        ON DELETE SET NULL;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'public_meta_db_dec_id_fkey'
    ) THEN
        ALTER TABLE public_meta_db
        ADD CONSTRAINT public_meta_db_dec_id_fkey
        FOREIGN KEY (dec_id)
        REFERENCES directed_event_catalysts(dec_id)
        ON DELETE RESTRICT;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'timely_meta_db_dec_id_fkey'
    ) THEN
        ALTER TABLE timely_meta_db
        ADD CONSTRAINT timely_meta_db_dec_id_fkey
        FOREIGN KEY (dec_id)
        REFERENCES directed_event_catalysts(dec_id)
        ON DELETE RESTRICT;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'insider_meta_db_dec_id_fkey'
    ) THEN
        ALTER TABLE insider_meta_db
        ADD CONSTRAINT insider_meta_db_dec_id_fkey
        FOREIGN KEY (dec_id)
        REFERENCES directed_event_catalysts(dec_id)
        ON DELETE RESTRICT;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'fed_meta_db_dec_id_fkey'
    ) THEN
        ALTER TABLE fed_meta_db
        ADD CONSTRAINT fed_meta_db_dec_id_fkey
        FOREIGN KEY (dec_id)
        REFERENCES directed_event_catalysts(dec_id)
        ON DELETE RESTRICT;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'fed_meta_sec_db_dec_id_fkey'
    ) THEN
        ALTER TABLE fed_meta_sec_db
        ADD CONSTRAINT fed_meta_sec_db_dec_id_fkey
        FOREIGN KEY (dec_id)
        REFERENCES directed_event_catalysts(dec_id)
        ON DELETE RESTRICT;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'fed_meta_cot_db_dec_id_fkey'
    ) THEN
        ALTER TABLE fed_meta_cot_db
        ADD CONSTRAINT fed_meta_cot_db_dec_id_fkey
        FOREIGN KEY (dec_id)
        REFERENCES directed_event_catalysts(dec_id)
        ON DELETE RESTRICT;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'fed_meta_usas_db_dec_id_fkey'
    ) THEN
        ALTER TABLE fed_meta_usas_db
        ADD CONSTRAINT fed_meta_usas_db_dec_id_fkey
        FOREIGN KEY (dec_id)
        REFERENCES directed_event_catalysts(dec_id)
        ON DELETE RESTRICT;
    END IF;
END $$;
