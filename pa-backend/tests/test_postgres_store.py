"""Integration tests. Use a disposable server via PA_TEST_POSTGRES_DSN."""

from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
import os
from pathlib import Path
import secrets
import shutil
import subprocess
from uuid import uuid4

import psycopg
from psycopg import sql
from psycopg.conninfo import make_conninfo
import pytest

from pa.store import PHASES, StaleLease, Store
from tools.migrate import migrate


REFERENCES = Path(__file__).resolve().parents[2] / "03_DATABASE"
ADMIN_DSN = os.environ.get("PA_TEST_POSTGRES_DSN")
pytestmark = pytest.mark.skipif(not ADMIN_DSN, reason="Needs a disposable PostgreSQL server")


@pytest.fixture
def database():
    suffix = uuid4().hex[:12]
    database = f"pa_test_{suffix}"
    role = f"pa_test_role_{suffix}"
    password = secrets.token_urlsafe()
    with psycopg.connect(ADMIN_DSN, autocommit=True) as conn:
        conn.execute(sql.SQL("CREATE DATABASE {}").format(sql.Identifier(database)))
        conn.execute(sql.SQL("CREATE ROLE {} LOGIN PASSWORD {}").format(sql.Identifier(role), sql.Literal(password)))
    try:
        owner = make_conninfo(ADMIN_DSN, dbname=database)
        runtime = make_conninfo(ADMIN_DSN, dbname=database, user=role, password=password)
        yield owner, runtime, role
    finally:
        with psycopg.connect(ADMIN_DSN, autocommit=True) as conn:
            conn.execute(sql.SQL("DROP DATABASE {} WITH (FORCE)").format(sql.Identifier(database)))
            conn.execute(sql.SQL("DROP ROLE {}").format(sql.Identifier(role)))


@pytest.fixture
def store(database):
    owner, runtime, role = database
    assert migrate(owner, runtime_role=role) == "fresh"
    return Store(runtime)


def now():
    return datetime.now(timezone.utc)


def request(cutoff=None):
    return {"request_id": str(uuid4()), "requested_at": cutoff or now(),
            "requested_by": "synthetic-admin", "environment": "TEST"}


def put(store, key, text, *, source="synthetic-feed", domain="public", at=None):
    return store.put_evidence(source, domain, {"external_id": key, "text": text, "url": "https://example.test/page"},
                              at or now())


def finish(store, run_id, outcome, consumed=(), *, mirror=False):
    if outcome in {"NO_ACTIONABLE_SIGNAL", "SIGNALS_SELECTED", "RESEARCH_ONLY"}:
        for phase in PHASES[1:7]:
            store.set_phase(run_id, phase)
    store.finalize(run_id, {"consumed_evidence": list(consumed)}, "# Fixture", outcome)
    store.close_run(run_id, "SKIPPED", "SAVED", mirror_max_attempts=2 if mirror else None)


def test_concurrent_intake_is_idempotent(store):
    batch = [request() for _ in range(5)]
    with ThreadPoolExecutor(max_workers=5) as threads:
        results = list(threads.map(lambda command: store.admit(command, {"fixture": True}), batch))
    admitted = [row for row in results if row["status"] == "ACCEPTED"]
    assert len(admitted) == 1
    assert {row["run_id"] for row in results} == {admitted[0]["run_id"]}
    replay = store.get_request(admitted[0]["request_id"])
    assert replay["cutoff"] == admitted[0]["cutoff"]
    finish(store, admitted[0]["run_id"], "INSUFFICIENT_REPORTS")
    assert store.get_request(admitted[0]["request_id"])["phase"] == "CLOSED"
    assert store.admit(request(batch[0]["requested_at"]), {})["status"] == "REJECTED"


def test_snapshot_revision_backlog_and_failed_replay(store):
    old_observation = now() - timedelta(days=3)
    first_item = put(store, "one", "first revision", at=old_observation)
    other_same_page = put(store, "two", "other item from same page")
    assert put(store, "one", "first revision") == first_item
    store.enrich_evidence(first_item, {"evidence": "first analysis"})
    cut = now()
    store.enrich_evidence(other_same_page, {"evidence": "late analysis"})
    updated = put(store, "one", "amended revision")
    assert updated["id"] == first_item["id"] and updated["revision"] != first_item["revision"]
    store.enrich_evidence(updated, {"evidence": "analysis of amended content"})
    failed = store.admit(request(cut), {})
    pinned = store.evidence(failed["run_id"], "public", ordinary=True)
    assert [(row["ref"], row["tag"]) for row in pinned] == [(first_item, "NEW")]
    store.enrich_evidence(first_item, {"evidence": "later interpretation of first revision"})
    assert store.evidence(failed["run_id"])[0]["analysis"]["evidence"] == "first analysis"
    finish(store, failed["run_id"], "RESEARCH_FAILED")
    replayed = store.admit(request(), {})
    active = store.evidence(replayed["run_id"])
    assert {row["ref"]["revision"] for row in active} == {updated["revision"], other_same_page["revision"]}
    finish(store, replayed["run_id"], "NO_ACTIONABLE_SIGNAL", [other_same_page], mirror=True)
    assert store.get_run(replayed["run_id"])["phase"] == "CLOSED"
    mirror = store.claim_jobs(["MIRROR"], 10, 20)[0]
    assert mirror["input"]["payload"]["phase"] == "CLOSED"
    assert mirror["input"]["key"] == replayed["request_id"]
    backlog = store.admit(request(), {"historical_evidence_days": 7})
    assert {row["ref"]["revision"]: row["tag"] for row in store.evidence(backlog["run_id"])} == {
        updated["revision"]: "BACKLOG", other_same_page["revision"]: "HISTORICAL",
    }
    assert store.evidence(backlog["run_id"], "public", limit=1, ordinary=True)[0]["ref"] == updated


def test_unconsumed_failed_run_membership_is_explicitly_replayed(store):
    reference = put(store, "state", "fixture")
    store.enrich_evidence(reference, {"evidence": "fixture analysis"})
    failed = store.admit(request(), {})
    finish(store, failed["run_id"], "INSUFFICIENT_REPORTS")
    replayed = store.admit(request(), {})
    assert store.evidence(replayed["run_id"])[0]["tag"] == "REPLAY"


def test_task_leases_fence_stale_writes_and_cap_retries(store):
    task_id = store.enqueue("ENRICH", "fixture-enrichment", {"example": True}, max_attempts=2)
    assert store.enqueue("ENRICH", "fixture-enrichment", {"example": True}) == task_id
    with pytest.raises(ValueError, match="already bound"):
        store.enqueue("ENRICH", "fixture-enrichment", {"example": False})
    first = store.claim_jobs(["ENRICH"], 1, 30)[0]
    reference = put(store, "lease", "fixture")
    with store.transaction() as conn:
        conn.execute("UPDATE pa.jobs SET lease_until = clock_timestamp() - interval '1 second' WHERE id = %s", (task_id,))
    second = store.claim_jobs(["ENRICH"], 1, 30)[0]
    assert second["lease_token"] != first["lease_token"]
    assert not store.renew_job(task_id, first["lease_token"], 60)
    assert store.renew_job(task_id, second["lease_token"], 60)
    assert not store.complete_job(task_id, first["lease_token"], {"stale": True})
    with pytest.raises(StaleLease):
        store.enrich_evidence(reference, {"stale": True}, lease=(task_id, first["lease_token"]))
    store.enrich_evidence(reference, {"current": True}, lease=(task_id, second["lease_token"]))
    assert store.complete_job(task_id, second["lease_token"], error="fixture exhausted", retry_delay=0)
    assert not store.claim_jobs(["ENRICH"], 1, 30)
    assert store.get_evidence(reference)["analysis"] == {"current": True}
    with store.transaction() as conn:
        assert conn.execute("SELECT status FROM pa.jobs WHERE id = %s", (task_id,)).fetchone()["status"] == "FAILED"


def test_concurrent_ticks_respect_shared_lane_capacity(store):
    for index in range(5):
        store.enqueue("COLLECT", f"fixture:{index}", {})
    with ThreadPoolExecutor(max_workers=4) as threads:
        counts = list(threads.map(lambda _: len(store.claim_jobs(["COLLECT"], 2, 30)), range(4)))
    assert sum(counts) == 2
    assert not store.claim_jobs(["COLLECT"], 2, 30)


def test_repeated_collection_preserves_both_raw_observations(store):
    first = store.record_collection("snapshot:1", "fixture-source", now(), "raw one", domain="public")
    second = store.record_collection("snapshot:2", "fixture-source", now(), "raw two", domain="public")
    payload = {"external_id": "fixture-item", "text": "same identified payload"}
    observed = store.put_evidence("fixture-source", "public", payload, now(), first)
    assert store.put_evidence("fixture-source", "public", payload, now(), second) == observed
    with store.transaction() as conn:
        rows = conn.execute("SELECT collection_id FROM pa.evidence_observations WHERE revision = %s ORDER BY collection_id",
                            (observed["revision"],)).fetchall()
    assert [str(row["collection_id"]) for row in rows] == [first, second]


def test_scores_write_once_and_dec_references_stay_in_run(store):
    run = store.admit(request(), {})
    run_id = run["run_id"]
    key = "TEST:X"
    store.ensure_candidate(run_id, key, {"hypothesis": "fixture"})
    store.save_dec(run_id, "parent", key, {"request": "fixture"})
    store.save_dec(run_id, "child", key, {"request": "fixture follow-up"}, parent_key="parent")
    dec_ref = put(store, "dec", "added after cutoff")
    store.link_dec_evidence(run_id, "child", dec_ref)
    assert store.evidence(run_id)[0]["tag"] == "DEC"
    assert not store.evidence(run_id, ordinary=True)
    roles = {"fed": True, "public": True, "timely": False, "insider": False}
    store.init_risk(run_id, key, roles)
    with pytest.raises(psycopg.errors.CheckViolation):
        store.accept_riser(run_id, key, 68)
    assert store.save_risk(run_id, key, "fed", "UNAVAILABLE", rationale="fixture N/A")
    assert store.redispatch_risk(run_id, key, "fed")
    assert not store.save_risk(run_id, key, "fed", "SCORED", 12, "stale attempt")
    assert store.save_risk(run_id, key, "fed", "SCORED", 43, "supported", attempt=2)
    assert store.save_risk(run_id, key, "public", "FAILED", rationale="fixture model failed")
    store.close_risk(run_id, key)
    store.accept_riser(run_id, key, 0)
    store.init_risk(run_id, key, roles)
    assert store.save_risk(run_id, key, "fed", "SCORED", 43, "supported", attempt=2)
    assert not store.save_risk(run_id, key, "fed", "SCORED", 21, "late", attempt=2)
    assert not store.redispatch_risk(run_id, key, "fed", attempt=3)
    with pytest.raises(psycopg.errors.CheckViolation):
        store.accept_riser(run_id, key, 69)
    with pytest.raises(psycopg.errors.CheckViolation):
        with store.transaction() as conn:
            conn.execute("UPDATE pa.scores SET score = NULL WHERE run_id = %s AND agent = 'fed'", (run_id,))
    finish(store, run_id, "RESEARCH_FAILED")
    later = store.admit(request(), {})["run_id"]
    store.ensure_candidate(later, key, {"hypothesis": "fixture"})
    with pytest.raises(psycopg.errors.ForeignKeyViolation):
        store.save_dec(later, "orphan", key, {"request": "fixture"}, parent_key="parent")
    with pytest.raises(psycopg.errors.ForeignKeyViolation):
        store.link_dec_evidence(later, "child", dec_ref)


def test_archive_and_runtime_permissions(store):
    reference = put(store, "receipt", "fixture")
    run = store.admit(request(), {})
    finish(store, run["run_id"], "INSUFFICIENT_REPORTS")
    assert store.summary(run["run_id"])["markdown"] == "# Fixture"
    assert store.ping()
    with pytest.raises(psycopg.errors.InsufficientPrivilege):
        with store.transaction() as conn:
            conn.execute("UPDATE pa.evidence_revisions SET payload = '{}' WHERE revision = %s", (reference["revision"],))
    with pytest.raises(psycopg.errors.InsufficientPrivilege):
        with store.transaction() as conn:
            conn.execute("DELETE FROM pa.artifacts")


@pytest.mark.parametrize("baseline", ["october_17_dump", "numbered_sql"])
def test_both_legacy_baselines_upgrade_without_modifying_history(database, baseline):
    owner, runtime, role = database
    psql = os.environ.get("PA_TEST_PSQL") or shutil.which("psql")
    if not psql:
        pytest.skip("The legacy pg_dump restore requires a PostgreSQL psql client")
    files = (list(REFERENCES.glob("PA_SCHEMA*.sql")) if baseline == "october_17_dump"
             else sorted((REFERENCES / "PSQL TABLES").glob("*.sql"))[:15])
    assert files
    for path in files:
        completed = subprocess.run([psql, "-X", "-q", "-v", "ON_ERROR_STOP=1", "-d", owner, "-f", str(path)],
                                   capture_output=True, text=True, check=False, timeout=60)
        assert completed.returncode == 0, completed.stderr
    run_id = uuid4()
    with psycopg.connect(owner) as conn:
        conn.execute("INSERT INTO public.runs(run_id,window_start,window_end) VALUES (%s,now()-interval '1 day',now())",
                     (run_id,))
    with pytest.raises(ValueError, match="Apply with --legacy"):
        migrate(owner, runtime_role=role)
    assert migrate(owner, runtime_role=role, allow_legacy=True) == baseline
    assert migrate(runtime, check=True) == baseline
    with psycopg.connect(owner) as conn:
        assert conn.execute("SELECT count(*) FROM public.runs WHERE run_id = %s", (run_id,)).fetchone()[0] == 1
    with pytest.raises(psycopg.errors.InsufficientPrivilege), psycopg.connect(runtime) as conn:
        conn.execute("SELECT * FROM public.candidacy_slate")


def test_drift_gate(database):
    owner, runtime, role = database
    assert migrate(owner, runtime_role=role) == "fresh"
    with psycopg.connect(owner) as conn:
        conn.execute("ALTER TABLE pa.runs ADD COLUMN unknown_production_field text")
    with pytest.raises(ValueError, match="differs from the applied migration catalog"):
        migrate(runtime, check=True)
