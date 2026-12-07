#!/usr/bin/env python3
"""Install the isolated PostgreSQL schema or validate an existing installation."""

import argparse
import hashlib
import json
import os
from pathlib import Path

import psycopg
from psycopg import sql
from psycopg.rows import dict_row


MIGRATIONS = Path(__file__).resolve().parents[1] / "migrations"
LEGACY_TABLES = (
    "candidacy_slate", "directed_event_catalysts", "fed_meta_cot_db", "fed_meta_db",
    "fed_meta_sec_db", "fed_meta_usas_db", "insider_meta_db", "public_meta_db", "runs",
    "shared_brain", "timely_meta_db", "workflow_events",
)
INSERT_TABLES = (
    "requests", "runs", "watermark", "configurations", "collections", "evidence_items",
    "evidence_revisions", "enrichments", "enrichment_publications", "candidates", "directed_research",
    "run_evidence", "evidence_consumptions", "scores", "jobs", "artifacts", "events", "evidence_observations",
)
UPDATE_COLUMNS = {
    "requests": ("run_id", "updated_at"),
    "runs": ("phase", "outcome", "delivery_status", "archive_status", "finalized_at", "closed_at", "updated_at"),
    "watermark": ("cutoff",),
    "configurations": ("config", "updated_at"),
    "candidates": ("research", "risk_closed_at", "riser_score"),
    "directed_research": ("result", "review"),
    "scores": ("status", "score", "rationale", "attempt", "updated_at"),
    "jobs": ("status", "result", "error", "attempts", "lease_until", "lease_token", "finished_at", "available_at"),
}


def _fingerprint(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()


def _catalog(conn, schema, tables=None):
    """A canonical catalog snapshot excluding generated owners and OIDs."""
    params = {"schema": schema, "tables": list(tables) if tables is not None else None}
    catalog = {}
    queries = {
        "columns": """
            SELECT t.relname AS table_name, a.attname AS name,
                   pg_catalog.format_type(a.atttypid, a.atttypmod) AS type,
                   a.attnotnull AS not_null, a.attidentity AS identity,
                   pg_catalog.pg_get_expr(d.adbin, d.adrelid) AS default
            FROM pg_catalog.pg_class t JOIN pg_catalog.pg_namespace n ON n.oid = t.relnamespace
            JOIN pg_catalog.pg_attribute a ON a.attrelid = t.oid
            LEFT JOIN pg_catalog.pg_attrdef d ON d.adrelid = t.oid AND d.adnum = a.attnum
            WHERE n.nspname = %(schema)s AND t.relkind IN ('r','p') AND a.attnum > 0 AND NOT a.attisdropped
              AND (%(tables)s::text[] IS NULL OR t.relname::text = ANY(%(tables)s))
            ORDER BY t.relname,a.attname""",
        "constraints": """
            SELECT t.relname AS table_name, c.conname AS name, c.contype AS type, c.convalidated AS validated,
                   pg_catalog.pg_get_constraintdef(c.oid) AS def
            FROM pg_catalog.pg_class t JOIN pg_catalog.pg_namespace n ON n.oid = t.relnamespace
            JOIN pg_catalog.pg_constraint c ON c.conrelid = t.oid AND c.contype <> 'n'
            WHERE n.nspname = %(schema)s AND (%(tables)s::text[] IS NULL OR t.relname::text = ANY(%(tables)s))
            ORDER BY t.relname,c.conname""",
        "indexes": """
            SELECT t.relname AS table_name, idx.relname AS name, i.indisvalid AS valid,
                   pg_catalog.pg_get_indexdef(i.indexrelid) AS def
            FROM pg_catalog.pg_class t JOIN pg_catalog.pg_namespace n ON n.oid = t.relnamespace
            JOIN pg_catalog.pg_index i ON i.indrelid = t.oid
            JOIN pg_catalog.pg_class idx ON idx.oid = i.indexrelid
            WHERE n.nspname = %(schema)s AND (%(tables)s::text[] IS NULL OR t.relname::text = ANY(%(tables)s))
            ORDER BY t.relname,idx.relname""",
        "triggers": """
            SELECT t.relname AS table_name, g.tgname AS name, g.tgenabled AS enabled,
                   pg_catalog.pg_get_triggerdef(g.oid) AS def
            FROM pg_catalog.pg_class t JOIN pg_catalog.pg_namespace n ON n.oid = t.relnamespace
            JOIN pg_catalog.pg_trigger g ON g.tgrelid = t.oid AND NOT g.tgisinternal
            WHERE n.nspname = %(schema)s AND (%(tables)s::text[] IS NULL OR t.relname::text = ANY(%(tables)s))
            ORDER BY t.relname,g.tgname""",
        "functions": """
            SELECT p.proname AS name, pg_catalog.pg_get_functiondef(p.oid) AS def
            FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
            WHERE n.nspname = %(schema)s AND p.prokind IN ('f','p')
              AND (%(tables)s::text[] IS NULL OR p.proname = 'set_updated_at')
            ORDER BY p.proname,p.proargtypes""",
    }
    for key, query in queries.items():
        catalog[key] = conn.execute(query, params).fetchall()
    return catalog


def _legacy(conn):
    names = conn.execute(
        """SELECT relname FROM pg_catalog.pg_class c JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname = 'public' AND c.relname::text = ANY(%s)""", (list(LEGACY_TABLES),)
    ).fetchall()
    if not names:
        return "fresh"
    if {row["relname"] for row in names} != set(LEGACY_TABLES):
        raise ValueError("Unrecognized legacy PostgreSQL schema: only part of the documented baseline exists")
    catalog = _catalog(conn, "public", LEGACY_TABLES)
    manifest = json.loads((MIGRATIONS / "legacy-baselines.json").read_text(encoding="utf-8"))
    signature = _fingerprint(catalog)
    for baseline, fingerprint in manifest.items():
        if fingerprint == signature:
            return baseline
    raise ValueError(f"Unrecognized legacy PostgreSQL schema fingerprint {signature}")


def _grant_runtime(conn, role):
    row = conn.execute(
        """SELECT rolcanlogin, rolsuper, rolcreaterole, rolcreatedb, rolreplication, rolbypassrls,
                  current_user = rolname AS is_owner
           FROM pg_catalog.pg_roles WHERE rolname = %s""",
        (role,),
    ).fetchone()
    if row is None or not row["rolcanlogin"] or any(value for flag, value in row.items() if flag != "rolcanlogin"):
        raise ValueError("Provision a dedicated, unprivileged PostgreSQL LOGIN role for the PA runtime")
    runtime = sql.Identifier(role)
    conn.execute(sql.SQL("GRANT USAGE ON SCHEMA pa TO {}").format(runtime))
    conn.execute(sql.SQL("GRANT SELECT ON ALL TABLES IN SCHEMA pa TO {}").format(runtime))
    conn.execute(sql.SQL("GRANT USAGE ON ALL SEQUENCES IN SCHEMA pa TO {}").format(runtime))
    conn.execute(sql.SQL("GRANT INSERT ON {} TO {}").format(
        sql.SQL(", ").join(sql.Identifier("pa", table) for table in INSERT_TABLES), runtime
    ))
    for table, fields in UPDATE_COLUMNS.items():
        conn.execute(sql.SQL("GRANT UPDATE ({}) ON {} TO {}").format(
            sql.SQL(", ").join(map(sql.Identifier, fields)), sql.Identifier("pa", table), runtime
        ))


def _installed(conn, files, *, require_complete):
    if conn.execute("SELECT to_regclass('pa.schema_migrations') AS ledger").fetchone()["ledger"] is None:
        raise ValueError("The PA migration ledger does not exist")
    installed = {row["version"]: row for row in conn.execute("SELECT * FROM pa.schema_migrations")}
    applied = files[:len(installed)]
    if not applied or set(installed) != {path.stem for path in applied}:
        raise ValueError("Installed migration history does not match this package")
    if require_complete and len(applied) != len(files):
        raise ValueError("The PA database has unapplied migrations")
    for path in applied:
        if installed[path.stem]["script_sha256"] != hashlib.sha256(path.read_bytes()).hexdigest():
            raise ValueError(f"Installed migration checksum differs for {path.stem}")
    latest = installed[applied[-1].stem]
    if latest["catalog_sha256"] != _fingerprint(_catalog(conn, "pa")):
        raise ValueError("The active PA schema differs from the applied migration catalog")
    return latest["legacy_baseline"], len(applied)


def migrate(dsn, runtime_role=None, allow_legacy=False, check=False):
    files = sorted(MIGRATIONS.glob("[0-9]*_*.sql"))
    if not files:
        raise ValueError("The package has no migrations")
    with psycopg.connect(dsn, row_factory=dict_row, connect_timeout=5) as conn:
        conn.execute("SET LOCAL search_path TO pg_catalog, public")
        if conn.info.server_version < 150000:
            raise ValueError("The PA schema requires PostgreSQL 15 or newer")
        if check:
            return _installed(conn, files, require_complete=True)[0]
        conn.execute("SELECT pg_advisory_xact_lock(hashtextextended('pa:migrations', 0))")
        namespace = conn.execute("SELECT to_regnamespace('pa') AS schema").fetchone()["schema"]
        if namespace is not None:
            baseline, applied = _installed(conn, files, require_complete=False)
        else:
            baseline = _legacy(conn)
            applied = 0
            if baseline != "fresh" and not allow_legacy:
                raise ValueError(f"Recognized {baseline} baseline. Apply with --legacy after testing a restored copy")
        for path in files[applied:]:
            data = path.read_bytes()
            conn.execute(data.decode("utf-8"))
            if applied == 0 and path == files[0]:
                conn.execute("""CREATE TABLE pa.schema_migrations (
                           version text PRIMARY KEY, script_sha256 text NOT NULL, catalog_sha256 text NOT NULL,
                           legacy_baseline text NOT NULL, installed_at timestamptz NOT NULL DEFAULT clock_timestamp()
                       )""")
            conn.execute(
                """INSERT INTO pa.schema_migrations (version,script_sha256,catalog_sha256,legacy_baseline)
                   VALUES (%s,%s,%s,%s)""",
                (path.stem, hashlib.sha256(data).hexdigest(), _fingerprint(_catalog(conn, "pa")), baseline),
            )
        _installed(conn, files, require_complete=True)
        if runtime_role:
            _grant_runtime(conn, runtime_role)
        return baseline


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--legacy", action="store_true", help="Allow an exact match to a supplied legacy baseline")
    parser.add_argument("--check", action="store_true", help="Read-only verification of a previously applied package")
    args = parser.parse_args()
    dsn = os.environ.get("PA_MIGRATION_DATABASE_URL") or (os.environ.get("PA_DATABASE_URL") if args.check else None)
    if not dsn:
        parser.error("Set PA_MIGRATION_DATABASE_URL, or PA_DATABASE_URL for --check")
    role = os.environ.get("PA_DB_RUNTIME_ROLE")
    if not args.check and not role:
        parser.error("Set PA_DB_RUNTIME_ROLE to the existing application role")
    try:
        baseline = migrate(dsn, runtime_role=role, check=args.check, allow_legacy=args.legacy)
    except (ValueError, psycopg.Error) as error:
        # Connection messages can include private endpoints. Give database diagnostics
        # only once PostgreSQL supplied a structured diagnostic with a SQLSTATE.
        if isinstance(error, psycopg.Error) and not error.sqlstate:
            parser.exit(1, "Migration failed to connect using the configured credentials\n")
        parser.exit(1, f"Migration failed: {error}\n")
    print(f"Verified PA migration catalog ({baseline} baseline)")


if __name__ == "__main__":
    main()
