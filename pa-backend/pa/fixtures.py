from datetime import timedelta

from .adapters import HTTPAdapters
from .policy import parse_time, strings, utcnow


class FixtureAdapters(HTTPAdapters):
    """Synthetic sources, models, and sinks for isolated deployments."""

    def __init__(self, archive_root=None):
        super().__init__(archive_root=archive_root)
        self.requests = []
        self.events = []
        self.messages = {}

    def fetch_source(self, source):
        item = {"external_id": f"synthetic-{source['key']}",
                "payload": {"ticker": "ZZFIX", "exchange": "XNAS", "text": "Synthetic candidate observation"}}
        return {"body": "synthetic observation", "body_encoding": "utf-8", "content_type": "text/plain",
                "observed_at": strings(utcnow()), "items": [item], "issues": []}

    def complete(self, model, prompt, payload, schema):
        mode = payload["mode"]
        if mode in ("ENRICH", "DATAREPORT", "NORMALIZE_FINDINGS", "DEC"):
            refs = [item["ref"] for item in payload["evidence"]][:1]
        elif mode == "SYNTHESIZE":
            refs = payload["references"][:1]
        elif mode == "DEC_REVIEW":
            refs = payload["result"]["evidence"][:1]
        elif mode == "RISK_SCORE":
            refs = [item["ref"] for item in payload["evidence"]][:1]
        else:
            refs = payload["candidate"]["evidence"][:1]
        findings = [{"finding": "Synthetic finding", "evidence": refs}] if refs else []
        if mode in ("ENRICH", "NORMALIZE_FINDINGS"):
            return {"summary": "Synthetic enrichment", "findings": findings}
        if mode == "DATAREPORT":
            return {"status": "USABLE" if refs else "UNUSABLE", "summary": "Synthetic DataReport",
                    "findings": findings, "limitations": [] if refs else ["No evidence at cutoff"]}
        if mode == "SYNTHESIZE":
            return {"analysis": "Synthetic cross-domain synthesis", "candidates": [{
                "ticker": "ZZFIX", "exchange": "XNAS", "thesis": "Synthetic long thesis", "horizon_weeks": 2,
                "evidence": refs, "dec": [{"domain": "fed", "mode": "REANALYSIS_REQUEST", "question": "Fixture reanalysis",
                                           "source_keys": [], "evidence": refs}],
            }] if refs else []}
        if mode == "DEC":
            return {"finding": "Synthetic directed evidence", "evidence": refs}
        if mode == "DEC_REVIEW":
            return {"decision": "VALIDATE" if refs else "INSUFFICIENT_EVIDENCE", "reason": "Synthetic review",
                    "evidence": refs, "follow_up": None}
        if mode in ("RISK_SCORE", "RISER_SCORE"):
            return {"status": "SCORED" if refs else "UNAVAILABLE", "score": 30 if refs else None,
                    "reason": "Synthetic assessment", "evidence": refs}
        return {"disposition": "SIGNAL_SELECTED" if payload["actionable_allowed"] else "WATCHLIST", "technical_score": 50,
                "reason": "Synthetic decision", "technical_comparison": "Synthetic comparison", "evidence": refs,
                "evidence_quality": "STRONG", "risk_preference": "MIXED", "catalyst_timing": "SUPPORTED",
                "setup": {"entry_low": 19, "entry_high": 20, "target": 22, "stop": 18,
                          "invalidation": "Synthetic stop", "derivation": "Synthetic method"}}

    def poll_base44(self):
        return {"requests": list(self.requests), "config": None}

    def publish_base44(self, event):
        self.events.append(event)
        self.requests = [item for item in self.requests if item["request_id"] != event["key"]]
        return {"ok": True}

    def market(self, instrument, as_of, lookback=120):
        cutoff = parse_time(as_of)
        bars = []
        for index in range(lookback):
            close = round(15 + index * 0.04, 2)
            bars.append({"timestamp": strings(cutoff - timedelta(days=lookback - 1 - index)),
                         "open": close - 0.1, "high": close + 0.3, "low": close - 0.25, "close": close,
                         "volume": 5000 + index})
        return {"instrument_id": instrument["instrument_id"], "exchange": instrument["exchange"], "interval": "1d",
                "timezone": "UTC", "currency": "USD", "adjustment_basis": "none", "source": "synthetic-fixture",
                "as_of": strings(cutoff), "observed_at": strings(cutoff), "bars": bars}

    def lookup_rocket(self, message_id, room_id, text=None):
        return self.messages.get(message_id)

    def send_rocket(self, message_id, room_id, text):
        return self.messages.setdefault(message_id, {"message_id": message_id, "room_id": room_id, "confirmed": True,
                                                     "confirmed_at": strings(utcnow())})
