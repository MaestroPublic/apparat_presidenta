"""Exercise the PA backend of a disposable TEST fixture over a loopback port-forward."""

import argparse
from datetime import UTC, datetime
import json
import os
import time
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener
from uuid import UUID, uuid4


OUTCOMES = ("SIGNALS_SELECTED", "NO_ACTIONABLE_SIGNAL", "INSUFFICIENT_REPORTS", "RESEARCH_ONLY")


class SmokeError(RuntimeError):
    """The fixture preflight or an end-to-end check failed."""


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, request, file, status, message, headers, new_url):
        return None


class FixtureClient:
    def __init__(self, origin, token):
        parts = urlsplit(origin)
        if (
            parts.scheme != "http"
            or parts.hostname not in ("127.0.0.1", "::1")
            or parts.username is not None
            or parts.password is not None
            or parts.path not in ("", "/")
            or parts.query
            or parts.fragment
            or not parts.port
        ):
            raise SmokeError("Use an explicit loopback origin such as http://127.0.0.1:18000")
        self.origin = f"http://{parts.netloc}"
        self.headers = {"Accept": "application/json", "Authorization": f"Bearer {token}"}
        self.opener = build_opener(ProxyHandler({}), NoRedirect())

    def request(self, path, *, method="GET", payload=None, expect=200):
        headers = self.headers.copy()
        body = None
        if payload is not None:
            headers["Content-Type"] = "application/json"
            body = json.dumps(payload).encode()
        request = Request(self.origin + path, data=body, headers=headers, method=method)
        try:
            response = self.opener.open(request, timeout=15)
        except HTTPError as error:
            response = error
        except (URLError, TimeoutError) as error:
            raise SmokeError(f"{method} {path} could not reach the fixture") from error
        with response:
            if response.code != expect:
                raise SmokeError(f"{method} {path} returned HTTP {response.code}, expected {expect}")
            try:
                data = json.loads(response.read(2_000_000))
            except ValueError as error:
                raise SmokeError(f"{method} {path} did not return a JSON object") from error
        if not isinstance(data, dict):
            raise SmokeError(f"{method} {path} did not return a JSON object")
        return data

    def tick(self, kind):
        data = self.request(f"/v1/ticks/{kind}", method="POST")
        if data.get("kind") != kind or type(data.get("processed")) is not int or data["processed"] < 0:
            raise SmokeError(f"Fixture {kind} tick returned an invalid count")
        return data["processed"]


def run_request():
    return {
        "request_id": str(uuid4()),
        "requested_at": datetime.now(UTC).isoformat(),
        "requested_by": "fixture-smoke",
        "environment": "TEST",
    }


def identifier(state):
    try:
        return str(UUID(state["run_id"]))
    except (KeyError, TypeError, ValueError, AttributeError) as error:
        raise SmokeError("Fixture returned an invalid run identifier") from error


def start(client, deadline):
    client.tick("collection")
    while client.tick("enrichment"):
        check_deadline(deadline, "enrichment to settle")
    request = run_request()
    first = client.request("/v1/runs", method="POST", payload=request)
    run_id = identifier(first)
    if first.get("status") != "ACCEPTED":
        raise SmokeError("Fixture start did not return an accepted run")
    repeated = client.request("/v1/runs", method="POST", payload=request)
    if identifier(repeated) != run_id or repeated.get("status") != "ACCEPTED":
        raise SmokeError("Repeating the same request did not preserve its run")
    competing = client.request("/v1/runs", method="POST", payload=run_request(), expect=409)
    if identifier(competing) != run_id or competing.get("status") != "REJECTED":
        raise SmokeError("Competing request was not rejected with the active run identifier")
    return run_id


def check_deadline(deadline, waiting_for):
    if time.monotonic() >= deadline:
        raise SmokeError(f"Timed out waiting for {waiting_for}. Use --resume if the run is active.")


def smoke(client, *, expected_outcome, timeout, start_only=False, resume=False):
    identity = client.request("/v1/status")
    if identity.get("environment") != "TEST" or identity.get("fixture") is not True or "active_run" not in identity:
        raise SmokeError("The endpoint did not confirm it is a TEST fixture. No work was dispatched.")
    client.request("/health/ready")
    active = identity["active_run"]
    deadline = time.monotonic() + timeout
    if resume:
        if not isinstance(active, dict):
            raise SmokeError("There is no active TEST fixture run to resume")
        run_id = identifier(active)
    else:
        if active is not None:
            raise SmokeError("A fixture run is already active. Use --resume to finish it.")
        run_id = start(client, deadline)
    if start_only:
        return {"run_id": run_id, "status": "ACCEPTED"}
    path = f"/v1/runs/{run_id}"
    current = client.request(path)
    while current.get("phase") != "CLOSED":
        check_deadline(deadline, "run closure")
        processed = client.tick("research") + client.tick("publication")
        current = client.request(path)
        if not processed and current.get("phase") != "CLOSED":
            time.sleep(0.5)
    if current.get("outcome") != expected_outcome:
        raise SmokeError(f"Fixture outcome was {current.get('outcome')}, expected {expected_outcome}")
    if current.get("archive_status") != "SAVED":
        raise SmokeError("The fixture did not confirm archive persistence")
    delivery = current.get("delivery_status")
    if delivery not in ("SENT", "SKIPPED") or (expected_outcome == "SIGNALS_SELECTED" and delivery != "SENT"):
        raise SmokeError(f"The fixture reported an unexpected delivery status: {delivery}")
    # Process the final run mirror, which is enqueued on closure.
    client.tick("publication")
    return {key: current[key] for key in ("run_id", "phase", "outcome", "delivery_status", "archive_status")}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--origin", default="http://127.0.0.1:18000")
    parser.add_argument("--expect", choices=OUTCOMES, default="SIGNALS_SELECTED")
    parser.add_argument("--timeout", type=int, default=180, help="Maximum wait for fixture work in seconds")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--start-only", action="store_true", help="Admit a run and leave it available for a recovery check")
    mode.add_argument("--resume", action="store_true", help="Drive the active fixture run to its terminal state")
    args = parser.parse_args()
    token = os.environ.get("PA_FIXTURE_TOKEN", "")
    if len(token) < 24 or not token.isascii() or any(char.isspace() for char in token):
        parser.error("Set PA_FIXTURE_TOKEN to the bearer value from the pa-fixture runtime Secret")
    if not 1 <= args.timeout <= 1800:
        parser.error("--timeout must be between 1 and 1800 seconds")
    try:
        result = smoke(FixtureClient(args.origin, token), expected_outcome=args.expect,
                       timeout=args.timeout, start_only=args.start_only, resume=args.resume)
    except (SmokeError, ValueError) as error:
        parser.exit(1, f"Fixture smoke failed: {error}\n")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
