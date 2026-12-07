import os
import json
from datetime import timedelta
from uuid import uuid4

import psycopg
import pytest
from fastapi.testclient import TestClient
from psycopg import sql
from psycopg.conninfo import make_conninfo

from pa.adapter_errors import AdapterError, MarketUnavailable, PendingDelivery
from pa.api import create_app
from pa.engine import Engine
from pa.fixtures import FixtureAdapters
from pa.policy import ROOT, PolicyError, ranking, strings, utcnow, validate_model, validate_setup
from pa.publication import evaluate_feedback
from pa.store import Store
from tools.migrate import migrate
from tools.pa_ops import stop_research


TOKEN = "fixture-authorized-api-token"
HEADERS = {"Authorization": f"Bearer {TOKEN}"}


class SyntheticScenario(FixtureAdapters):
    def __init__(self, path, missing=()):
        super().__init__(path)
        self.missing = set(missing)
        self.seen = []
        self.timed_out = False

    def complete(self, model, prompt, payload, schema):
        self.seen.append(payload)
        result = super().complete(model, prompt, payload, schema)
        if payload["mode"] == "DATAREPORT" and payload["role"] in self.missing:
            return {**result, "status": "UNUSABLE", "findings": [], "limitations": ["Fixture coverage gap"]}
        if payload["mode"] == "RISK_SCORE" and payload["role"] == "fed" and "prior_unavailable_reason" not in payload:
            return {"status": "UNAVAILABLE", "score": None, "reason": "Fixture first response", "evidence": []}
        return result

    def send_rocket(self, message_id, room_id, text):
        receipt = super().send_rocket(message_id, room_id, text)
        if not self.timed_out:
            self.timed_out = True
            raise PendingDelivery("Fixture ack lost after accepting message")
        return receipt


@pytest.fixture
def database():
    admin = os.getenv("PA_ENGINE_TEST_ADMIN_DSN")
    if not admin:
        pytest.skip("Set PA_ENGINE_TEST_ADMIN_DSN to a disposable PostgreSQL server with CREATE DATABASE")
    name = "pa_engine_test_" + uuid4().hex[:18]
    with psycopg.connect(admin, autocommit=True) as connection:
        connection.execute(sql.SQL("CREATE DATABASE {} TEMPLATE template0").format(sql.Identifier(name)))
    test_dsn = make_conninfo(admin, dbname=name)
    try:
        migrate(test_dsn)
        yield Store(test_dsn)
    finally:
        with psycopg.connect(admin, autocommit=True) as connection:
            connection.execute(sql.SQL("DROP DATABASE {}").format(sql.Identifier(name)))


def tick(client, name):
    response = client.post(f"/v1/ticks/{name}", headers=HEADERS)
    assert response.status_code == 200, response.text
    return response.json()["processed"]


def request():
    return {"request_id": str(uuid4()), "requested_at": strings(utcnow()), "requested_by": "fixture-admin", "environment": "TEST"}


def drain(client, store, run_id):
    for _ in range(40):
        tick(client, "research")
        tick(client, "publication")
        # Move a controlled fixture retry due now instead of sleeping for the production backoff.
        with store.transaction() as conn:
            conn.execute("UPDATE pa.jobs SET available_at = clock_timestamp() WHERE status = 'READY' AND kind = 'DELIVER'")
        phase = client.get(f"/v1/runs/{run_id}", headers=HEADERS).json()["phase"]
        if phase == "CLOSED":
            for _ in range(3):
                tick(client, "publication")
            return
    pytest.fail(f"Run did not close: {store.get_run(run_id)['phase']}")


def test_degraded_bridge_to_delivery_and_archive(database, tmp_path):
    adapters = SyntheticScenario(tmp_path, missing=("timely", "insider"))
    service = Engine(database, adapters, "TEST", fixture=True)
    with TestClient(create_app(service, TOKEN)) as client:
        assert client.get("/health/ready").status_code == 200
        assert client.get("/v1/status").status_code == 401
        assert client.get("/v1/status", headers=HEADERS).json()["fixture"] is True
        assert client.post("/v1/ticks/collection").status_code == 401
        assert tick(client, "collection") == 4
        assert tick(client, "collection") == 0
        assert tick(client, "enrichment") == 4
        first, competing = sorted([request(), request()], key=lambda item: (item["requested_at"], item["request_id"]))
        adapters.requests.extend([first, competing])
        assert tick(client, "bridge") == 2
        started = database.get_request(first["request_id"])
        run_id = started["run_id"]
        assert started["status"] == "ACCEPTED"
        assert client.post("/v1/runs", json=first, headers=HEADERS).json()["run_id"] == run_id
        assert client.post("/v1/runs", json=competing, headers=HEADERS).status_code == 409
        rejected = database.get_request(competing["request_id"])
        drain(client, database, run_id)
        assert database.get_request(competing["request_id"]) == rejected
    run = database.get_run(run_id)
    artifact = database.summary(run_id)["summary"]
    assert run["outcome"] == "SIGNALS_SELECTED"
    assert run["delivery_status"] == "SENT" and run["archive_status"] == "SAVED"
    assert artifact["coverage"] == "DEGRADED" and len(artifact["signals"]) == 1
    risk = artifact["signals"][0]["risk"]
    assert risk["fed"]["score"] == 30 and risk["timely"]["status"] == "NOT_ELIGIBLE"
    packets = [packet for packet in adapters.seen if packet["mode"] == "RISK_SCORE"]
    assert {packet["role"] for packet in packets} == {"fed", "public"}
    assert len(packets) == 3 and sum("prior_unavailable_reason" in packet for packet in packets) == 1
    assert all(not {"reports", "technical", "riser", "independent_assessments"}.intersection(packet) for packet in packets)
    assert len(adapters.messages) == 1 and adapters.timed_out
    assert any(event["type"] == "run_state" and event["payload"]["phase"] == "CLOSED" for event in adapters.events)
    jobs = database.jobs(run_id)
    assert any(row["kind"] == "FEEDBACK" and row["status"] == "READY" for row in jobs)
    manifest = next(row["result"]["manifest"] for row in jobs if row["kind"] == "ARCHIVE")
    assert (tmp_path / manifest["path"]).is_file()


def test_insufficient_reports_close_without_synthesis(database, tmp_path):
    adapters = SyntheticScenario(tmp_path)
    with TestClient(create_app(Engine(database, adapters, "TEST", fixture=True), TOKEN)) as client:
        started = client.post("/v1/runs", json=request(), headers=HEADERS).json()
        drain(client, database, started["run_id"])
    assert database.get_run(started["run_id"])["outcome"] == "INSUFFICIENT_REPORTS"
    assert all(packet["mode"] == "DATAREPORT" for packet in adapters.seen)


def test_unusable_ticker_data_completes_without_a_signal(database, tmp_path):
    class MissingTicker(FixtureAdapters):
        def market(self, instrument, as_of, lookback=120):
            raise MarketUnavailable("No bars for the synthetic ticker")

    adapters = MissingTicker(tmp_path)
    with TestClient(create_app(Engine(database, adapters, "TEST", fixture=True), TOKEN)) as client:
        tick(client, "collection")
        tick(client, "enrichment")
        started = client.post("/v1/runs", json=request(), headers=HEADERS).json()
        drain(client, database, started["run_id"])
    summary = database.summary(started["run_id"])["summary"]
    assert summary["outcome"] == "NO_ACTIONABLE_SIGNAL"
    assert summary["signals"] == []
    assert summary["candidates"][0]["decision"]["disposition"] == "INSUFFICIENT_DATA"


def test_score_contract_rejects_unscoped_references_and_accepts_zero():
    large_id = {"type": "evidence", "id": "9007199254740993", "revision": "1"}
    result = {"status": "SCORED", "score": 0, "reason": "Fixture reason", "evidence": [large_id]}
    assert validate_model("RISK_SCORE", result, {"scope": [{"ref": large_id}]})["score"] == 0
    with pytest.raises(PolicyError, match="outside"):
        validate_model("RISK_SCORE", result, {"scope": []})
    with pytest.raises(PolicyError, match="reason"):
        validate_model("RISK_SCORE", {**result, "reason": " \t"}, {"scope": [{"ref": large_id}]})


def test_long_selection_geometry_and_ranking():
    setup = {"entry_low": 19, "entry_high": 20, "target": 22, "stop": 18, "invalidation": "Fixture", "derivation": "Fixture"}
    assert validate_setup(setup)
    assert not validate_setup({**setup, "stop": 21})
    winner = {"instrument_id": "XNAS:A", "riser": {"score": 30}, "decision": {"evidence_quality": "STRONG", "risk_preference": "MIXED", "technical_score": 50, "catalyst_timing": "SUPPORTED"}}
    lower = {**winner, "instrument_id": "XNAS:AA", "riser": {"score": 29}}
    assert sorted([lower, winner], key=ranking)[0] == winner


def test_feedback_discloses_intrabar_ambiguity():
    start = utcnow() - timedelta(days=8)
    policy = {"method": "daily_bar_target_and_stop_v1", "horizon_days": 7, "version": "fixture"}
    setup = {"entry_low": 19, "entry_high": 20, "target": 22, "stop": 18}
    bar = {"timestamp": strings(start + timedelta(days=1)), "high": 22, "low": 19}
    market = {"interval": "1d", "observed_at": strings(utcnow()), "source": "fixture", "bars": [bar]}
    result = evaluate_feedback({"published_at": strings(start), "policy": policy, "setup": setup}, market)
    assert result["outcome"] == "AMBIGUOUS_BAR"


def test_publication_repairs_reuse_saved_run_and_lookup_only(database, tmp_path, monkeypatch):
    class FailingPublication(FixtureAdapters):
        available = False
        send_attempts = 0

        def archive(self, run_id, artifacts):
            if not self.available:
                raise AdapterError("Fixture archive unavailable")
            return super().archive(run_id, artifacts)

        def publish_base44(self, event):
            if not self.available and event["type"] == "run_state" and event["payload"]["phase"] == "CLOSED":
                raise AdapterError("Fixture mirror unavailable")
            return super().publish_base44(event)

        def lookup_rocket(self, message_id, room_id, text=None):
            return super().lookup_rocket(message_id, room_id, text) if self.available else None

        def send_rocket(self, message_id, room_id, text):
            self.send_attempts += 1
            super().send_rocket(message_id, room_id, text)
            raise PendingDelivery("Fixture ignored remote acknowledgement")

    config = json.loads((ROOT / "fixtures/config.json").read_text(encoding="utf-8"))
    config["operational"]["max_attempts"] = 1
    config_path = tmp_path / "test-config.json"
    config_path.write_text(json.dumps(config), encoding="utf-8")
    monkeypatch.setenv("PA_CONFIG_PATH", str(config_path))
    adapters = FailingPublication(tmp_path)
    with TestClient(create_app(Engine(database, adapters, "TEST", fixture=True), TOKEN)) as client:
        run_id = client.post("/v1/runs", json=request(), headers=HEADERS).json()["run_id"]
        drain(client, database, run_id)
        initial = database.summary(run_id)
        state = client.get("/v1/status", headers=HEADERS).json()
        assert state["active_run"] is None
        faults = {job["kind"]: job["job_id"] for job in state["publication_failures"]}
        assert set(faults) == {"ARCHIVE", "DELIVER", "MIRROR"}
        assert database.get_run(run_id)["delivery_status"] == "UNCERTAIN"
        adapters.available = True
        for failed_id in faults.values():
            repair = database.retry_publication(failed_id)
            assert database.retry_publication(failed_id) == repair
        for _ in range(4):
            tick(client, "publication")
        assert client.get("/v1/status", headers=HEADERS).json()["publication_failures"] == []
        final = database.get_run(run_id)
        assert final["archive_status"] == "SAVED" and final["delivery_status"] == "SENT"
        assert database.summary(run_id) == initial
        assert adapters.send_attempts == 1
        assert any(event["type"] == "run_state" and event["payload"]["delivery_status"] == "SENT" for event in adapters.events)


def test_operator_stops_unfinished_run_and_fences_lease(database, tmp_path):
    service = Engine(database, FixtureAdapters(tmp_path), "TEST", fixture=True)
    with TestClient(create_app(service, TOKEN)) as client:
        run_id = client.post("/v1/runs", json=request(), headers=HEADERS).json()["run_id"]
        service.advance()
        lease = database.claim_jobs(("DATAREPORT",), 1, 90)[0]
        assert stop_research(database, run_id, "Fixture recovery test")["outcome"] == "RESEARCH_FAILED"
        assert not database.complete_job(lease["id"], lease["lease_token"], {"stale": True})
        with pytest.raises(ValueError, match="unfinished"):
            stop_research(database, run_id, "Fixture recovery replay")
        drain(client, database, run_id)
        assert database.get_run(run_id)["phase"] == "CLOSED"
        assert database.summary(run_id)["summary"]["failure_reason"] == "Fixture recovery test"
        assert client.post("/v1/runs", json=request(), headers=HEADERS).status_code == 200
