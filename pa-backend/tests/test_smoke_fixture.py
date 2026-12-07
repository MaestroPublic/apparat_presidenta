import unittest
from uuid import uuid4

from tools.smoke_fixture import FixtureClient, SmokeError, smoke


class SmokeFixtureTests(unittest.TestCase):
    def test_refuses_remote_and_ambiguous_origins(self):
        for origin in ("http://localhost:8000", "http://192.168.1.2:8000", "http://127.0.0.1:8000/v1"):
            with self.subTest(origin=origin), self.assertRaises(SmokeError):
                FixtureClient(origin, "fixture-only-token")

    def test_does_not_dispatch_to_a_non_fixture(self):
        class NonFixture:
            def request(self, path, *, method="GET"):
                self.calls.append((method, path))
                return {"environment": "TEST", "fixture": False, "active_run": None}

        client = NonFixture()
        client.calls = []
        with self.assertRaisesRegex(SmokeError, "No work was dispatched"):
            smoke(client, expected_outcome="SIGNALS_SELECTED", timeout=1)
        self.assertEqual(client.calls, [("GET", "/v1/status")])

    def test_resume_runs_existing_admission_to_completion(self):
        run_id = str(uuid4())

        class PausedFixture:
            def __init__(self):
                self.ticks = []

            def request(self, path):
                if path == "/v1/status":
                    return {"environment": "TEST", "fixture": True, "active_run": {"run_id": run_id}}
                if path == "/health/ready":
                    return {"status": "READY"}
                if path != f"/v1/runs/{run_id}":
                    raise AssertionError("Resume requested another run")
                return {
                    "run_id": run_id,
                    "phase": "CLOSED" if self.ticks else "REPORTS",
                    "outcome": "SIGNALS_SELECTED",
                    "delivery_status": "SENT",
                    "archive_status": "SAVED",
                }

            def tick(self, kind):
                self.ticks.append(kind)
                return 1

        client = PausedFixture()
        result = smoke(client, expected_outcome="SIGNALS_SELECTED", timeout=1, resume=True)
        self.assertEqual(result["run_id"], run_id)
        self.assertEqual(client.ticks, ["research", "publication", "publication"])
