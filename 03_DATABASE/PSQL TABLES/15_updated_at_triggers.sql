/*
FILE: 15_updated_at_triggers.sql

PURPOSE:
Automatically updates updated_at = NOW() before any UPDATE on these tables.

Run after:
- all table files
- 14_helpers.sql
*/

DROP TRIGGER IF EXISTS trg_runs_updated_at ON runs;
CREATE TRIGGER trg_runs_updated_at
BEFORE UPDATE ON runs
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_public_meta_db_updated_at ON public_meta_db;
CREATE TRIGGER trg_public_meta_db_updated_at
BEFORE UPDATE ON public_meta_db
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_timely_meta_db_updated_at ON timely_meta_db;
CREATE TRIGGER trg_timely_meta_db_updated_at
BEFORE UPDATE ON timely_meta_db
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_insider_meta_db_updated_at ON insider_meta_db;
CREATE TRIGGER trg_insider_meta_db_updated_at
BEFORE UPDATE ON insider_meta_db
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_fed_meta_db_updated_at ON fed_meta_db;
CREATE TRIGGER trg_fed_meta_db_updated_at
BEFORE UPDATE ON fed_meta_db
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_fed_meta_sec_db_updated_at ON fed_meta_sec_db;
CREATE TRIGGER trg_fed_meta_sec_db_updated_at
BEFORE UPDATE ON fed_meta_sec_db
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_fed_meta_cot_db_updated_at ON fed_meta_cot_db;
CREATE TRIGGER trg_fed_meta_cot_db_updated_at
BEFORE UPDATE ON fed_meta_cot_db
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_fed_meta_usas_db_updated_at ON fed_meta_usas_db;
CREATE TRIGGER trg_fed_meta_usas_db_updated_at
BEFORE UPDATE ON fed_meta_usas_db
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_directed_event_catalysts_updated_at
ON directed_event_catalysts;
CREATE TRIGGER trg_directed_event_catalysts_updated_at
BEFORE UPDATE ON directed_event_catalysts
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_candidacy_slate_updated_at ON candidacy_slate;
CREATE TRIGGER trg_candidacy_slate_updated_at
BEFORE UPDATE ON candidacy_slate
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_shared_brain_updated_at ON shared_brain;
CREATE TRIGGER trg_shared_brain_updated_at
BEFORE UPDATE ON shared_brain
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();
