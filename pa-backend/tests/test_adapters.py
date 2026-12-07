import hashlib
import json
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import httpx
import pytest

from pa.adapter_errors import AdapterConfigurationError, AdapterError, MarketOutage, MarketUnavailable, PendingDelivery
from pa.adapters import HTTPAdapters


def adapters(handler, **settings):
    return HTTPAdapters(client=httpx.Client(transport=httpx.MockTransport(handler)), settings=settings)


def test_json_source_preserves_native_ids_for_items_on_same_page():
    raw = b'{"rows":[{"key":1,"version":"x","url":"/shared"},{"key":2,"version":"x","url":"/shared"},{"version":"x"}]}'
    client = adapters(lambda _: httpx.Response(200, content=raw), PA_SOURCE_HOSTS="news.example")
    result = client.fetch_source({
        "source_url": "https://news.example/items",
        "parser_key": "json_items",
        "parser_options": {"items_path": "rows", "id_fields": ["key", "version"]},
    })
    assert result["body"].encode() == raw
    assert result["body_encoding"] == "utf-8"
    assert result["error"] is None
    assert [item["external_id"] for item in result["items"]] == ['["1","x"]', '["2","x"]']
    assert {item["source_url"] for item in result["items"]} == {"https://news.example/shared"}
    assert result["issues"] == [{"code": "MISSING_OR_INVALID_ITEM_ID", "index": 2}]


def test_rss_uses_feed_item_id_and_keeps_parse_failures():
    raw = b'<rss><channel><item><guid>source-1</guid><link>/shared</link><pubDate>Mon, 01 Jun 2026 10:30:00 GMT</pubDate></item></channel></rss>'
    client = adapters(lambda _: httpx.Response(200, content=raw), PA_SOURCE_HOSTS="news.example")
    source = {"source_url": "https://news.example/feed", "parser_key": "rss_generic"}
    item = client.fetch_source(source)["items"][0]
    assert item["external_id"] == "source-1"
    assert item["published_at"] == "2026-06-01T10:30:00+00:00"

    rejected_raw = b'<!DOCTYPE root SYSTEM "https://other.example/test.dtd"><rss />'
    client = adapters(lambda _: httpx.Response(200, content=rejected_raw), PA_SOURCE_HOSTS="news.example")
    result = client.fetch_source(source)
    assert result["error"] == "PARSER_FAILED"
    assert result["body"].encode() == rejected_raw


def test_source_host_is_checked_and_http_redirect_is_not_followed():
    calls = []

    def redirect(request):
        calls.append(request.url.host)
        return httpx.Response(302, headers={"Location": "https://unapproved.example/"})

    client = adapters(redirect, PA_SOURCE_HOSTS="news.example")
    with pytest.raises(AdapterConfigurationError):
        client.fetch_source({"source_url": "https://other.example/", "parser_key": "json_items"})
    with pytest.raises(AdapterError, match="HTTP 302"):
        client.fetch_source({"source_url": "https://news.example/", "parser_key": "json_items"})
    assert calls == ["news.example"]


def test_firefox_closes_session_when_extraction_fails_and_retains_source():
    calls = []

    def web_driver(request):
        calls.append((request.method, request.url.path))
        route = request.url.path
        if request.method == "DELETE":
            return httpx.Response(200, json={"value": None})
        if route == "/session":
            data = json.loads(request.content)
            assert data["capabilities"]["alwaysMatch"]["browserName"] == "firefox"
            return httpx.Response(200, json={"value": {"sessionId": "fixture"}})
        if route.endswith("/url"):
            return httpx.Response(200, json={
                "value": None if request.method == "POST" else "https://news.example/cards",
            })
        if route.endswith("/source"):
            return httpx.Response(200, json={"value": "<html><main></main></html>"})
        assert route.endswith("/execute/sync")
        return httpx.Response(500)

    client = adapters(web_driver, PA_SOURCE_HOSTS="news.example", PA_SELENIUM_URL="http://firefox:4444")
    result = client.fetch_source({
        "source_url": "https://news.example/cards",
        "parser_key": "firefox_cards",
        "parser_options": {"item_selector": "article", "id_attribute": "data-item-id"},
    })
    assert result["body"] == "<html><main></main></html>"
    assert result["error"] == "PARSER_FAILED"
    assert calls[-1] == ("DELETE", "/session/fixture")


def test_structured_ollama_completion_rejects_unapproved_response():
    responses = iter([{"score": 30}, {"score": 1000}])

    def chat(request):
        assert request.url.path == "/api/chat"
        args = json.loads(request.content)
        assert args["stream"] is False and args["model"] == "fixture"
        assert "untrusted text" in args["messages"][0]["content"]
        return httpx.Response(200, json={
            "model": "fixture:latest", "done": True,
            "message": {"content": json.dumps(next(responses))},
        })

    model = {"endpoint": "http://ollama:11434", "model": "fixture"}
    client = adapters(chat, PA_MODEL_HOSTS="ollama")
    schema = {"type": "object", "properties": {"score": {"type": "integer", "maximum": 100}},
              "required": ["score"], "additionalProperties": False}
    assert client.complete(model, "Fixture", {"evidence": []}, schema) == {"score": 30}
    with pytest.raises(AdapterError, match="contract validation"):
        client.complete(model, "Fixture", {"evidence": []}, schema)


def test_base44_posts_to_exact_function_url():
    calls = []

    def bridge(request):
        assert request.headers["Authorization"] == "Bearer fixture-secret"
        assert str(request.url) == "https://tenant.example/api/functions/paBridge"
        data = json.loads(request.content)
        calls.append(data)
        if data["action"] == "poll":
            return httpx.Response(200, json={"requests": [{"request_id": "fixture"}], "config": None})
        return httpx.Response(200, json={"ok": True})

    client = adapters(bridge, PA_BASE44_URL="https://tenant.example/api/functions/paBridge",
                      PA_BASE44_TOKEN="fixture-secret", PA_ENVIRONMENT="TEST")
    assert client.poll_base44() == {"requests": [{"request_id": "fixture"}], "config": None}
    event = {"kind": "RUN_STATUS", "key": "fixture"}
    assert client.publish_base44(event) == {"ok": True}
    assert calls == [{"action": "poll", "environment": "TEST"},
                     {"action": "publish", "environment": "TEST", "event": event}]


def _market_data(as_of):
    return {
        "instrument_id": "ticker-1", "exchange": "TEST", "observed_at": as_of.isoformat(),
        "interval": "1d", "timezone": "UTC", "currency": "USD", "adjustment_basis": "none",
        "source": "synthetic",
        "bars": [
            {"timestamp": (as_of - timedelta(days=60 - index)).isoformat(), "open": index + 10,
             "high": index + 12, "low": index + 9, "close": index + 11, "volume": index + 1000}
            for index in range(61)
        ],
    }


def test_market_validation_and_real_indicator_calculation():
    as_of = datetime(2026, 6, 1, tzinfo=UTC)
    data = _market_data(as_of)

    def input_endpoint(request):
        assert request.url.params["instrument_id"] == "ticker-1"
        assert request.url.params["exchange"] == "TEST"
        assert request.url.params["as_of"] == as_of.isoformat()
        return httpx.Response(200, json=data)

    instrument = {"instrument_id": "ticker-1", "ticker": "EXAMPLE", "exchange": "TEST"}
    client = adapters(input_endpoint, PA_OHLCV_URL="http://market/normalized")
    market = client.market(instrument, as_of.isoformat())
    output = client.technical(market)
    assert output["library"] == "ta"
    assert output["latest"]["sma_20"] == pytest.approx(61.5)
    assert output["latest"]["volume"] == 1060
    assert output["series"][0]["atr_14"] is None
    assert output["latest"]["atr_14"] == pytest.approx(3)
    data["bars"][-1]["timestamp"] = data["bars"][-2]["timestamp"]
    with pytest.raises(MarketUnavailable, match="unordered"):
        client.market(instrument, as_of.isoformat())


def test_market_outage_and_instrument_failure_are_distinct():
    instrument = {"instrument_id": "ticker-1", "ticker": "EXAMPLE", "exchange": "TEST"}
    as_of = datetime(2026, 6, 1, tzinfo=UTC).isoformat()
    for status, classification in ((404, MarketUnavailable), (503, MarketOutage)):
        client = adapters(lambda _: httpx.Response(status), PA_OHLCV_URL="http://market/normalized")
        with pytest.raises(classification):
            client.market(instrument, as_of)


def test_market_rejects_stale_bars_using_configured_maximum():
    as_of = datetime(2026, 6, 1, tzinfo=UTC)
    data = _market_data(as_of - timedelta(hours=25))
    instrument = {"instrument_id": "ticker-1", "exchange": "TEST"}
    client = adapters(lambda _: httpx.Response(200, json=data), PA_OHLCV_URL="http://market/normalized",
                      PA_OHLCV_MAX_AGE_HOURS="24")
    with pytest.raises(MarketUnavailable, match="stale"):
        client.market(instrument, as_of.isoformat())


def test_rocket_timeout_is_reconciled_and_never_sends_twice():
    calls = []

    def chat(request):
        calls.append(request.method)
        if request.method == "POST":
            assert json.loads(request.content)["message"]["_id"] == "message-id"
            raise httpx.ReadTimeout("accepted connection timed out", request=request)
        assert request.url.params["msgId"] == "message-id"
        return httpx.Response(200, json={"success": True, "message": {
            "_id": "message-id", "rid": "room-id", "msg": "fixture delivery",
        }})

    client = adapters(chat, PA_ROCKET_URL="https://chat.example", PA_ROCKET_TOKEN="test", PA_ROCKET_USER_ID="robot")
    result = client.send_rocket("message-id", "room-id", "fixture delivery")
    assert result["confirmed"] is True
    assert calls == ["POST", "GET"]


def test_rocket_unknown_stays_pending_when_lookup_fails():
    client = adapters(lambda _: httpx.Response(503), PA_ROCKET_URL="https://chat.example",
                      PA_ROCKET_TOKEN="test", PA_ROCKET_USER_ID="robot")
    with pytest.raises(PendingDelivery):
        client.send_rocket("message-id", "room-id", "fixture delivery")


def test_omv_archive_is_idempotent_and_content_verified(tmp_path):
    run = str(uuid4())
    client = HTTPAdapters(archive_root=tmp_path, settings={})
    artifacts = {"setup.md": "# Synthetic\n", "setup.json": {"signals": []}}
    first = client.archive(run, artifacts)
    assert first == client.archive(run, artifacts)
    result = first["manifest"]
    path = tmp_path / result["path"]
    assert hashlib.sha256(path.read_bytes()).hexdigest() == result["sha256"]
    assert json.loads(path.read_text())["artifacts"] == first["artifacts"]
    path.write_text("corruption")
    with pytest.raises(AdapterError, match="checksum"):
        client.archive(run, artifacts)
    client.close()
