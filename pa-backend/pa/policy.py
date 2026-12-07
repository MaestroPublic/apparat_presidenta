import hashlib
import json
import math
import os
from datetime import UTC, datetime
from pathlib import Path
from uuid import UUID

from jsonschema import Draft202012Validator


ROOT = Path(__file__).resolve().parents[1]
DOMAINS = ("fed", "public", "timely", "insider")
PROMPTS = {
    "fed": "FedMeta_aiprompt.md",
    "public": "PublicMeta_aiprompt.md",
    "timely": "TimelyMeta_aiprompt.md",
    "insider": "InsiderMeta_aiprompt.md",
    "consensus": "MetaConsensus.md",
}
LIMITS = {
    "max_attempts": (1, 5, 3),
    "lease_seconds": (30, 3600, 180),
    "jobs_per_tick": (1, 20, 4),
    "report_evidence_limit": (1, 250, 40),
    "max_dec_tasks": (0, 24, 8),
    "max_dec_depth": (0, 5, 2),
    "max_candidates": (1, 200, 50),
    "market_lookback": (50, 1000, 120),
}
_MODEL_SCHEMA = json.loads((ROOT / "specs/model.schema.json").read_text(encoding="utf-8"))


class PolicyError(ValueError):
    """An input cannot be used under the approved configuration."""


def utcnow():
    return datetime.now(UTC)


def parse_time(value):
    if isinstance(value, str):
        value = datetime.fromisoformat(value.replace("Z", "+00:00"))
    if not isinstance(value, datetime) or value.utcoffset() is None:
        raise PolicyError("An RFC3339 timestamp with an explicit offset is required")
    return value.astimezone(UTC)


def strings(value):
    if isinstance(value, datetime):
        return value.astimezone(UTC).isoformat(timespec="microseconds").replace("+00:00", "Z")
    if isinstance(value, UUID):
        return str(value)
    if isinstance(value, dict):
        return {str(key): strings(item) for key, item in value.items()}
    if isinstance(value, (list, tuple)):
        return [strings(item) for item in value]
    return value


def digest(value):
    data = json.dumps(strings(value), sort_keys=True, ensure_ascii=False, allow_nan=False)
    return hashlib.sha256(data.encode()).hexdigest()


def approved(value):
    return isinstance(value, dict) and value.get("approved") is True and bool(value.get("version"))


def signal_policy(config):
    strategy = config.get("strategy", {})
    return (approved(strategy) and bool(strategy.get("instructions"))
            and all(strategy.get("setup_policy", {}).get(field) for field in ("entry", "target", "stop", "invalidation"))
            and config.get("technical", {}).get("input_verified") is True
            and config.get("publishing", {}).get("signals_enabled") is True)


def feedback_policy(config):
    feedback = config.get("feedback", {})
    days = feedback.get("horizon_days")
    return (approved(feedback) and type(days) is int and 1 <= days <= 365
            and feedback.get("method") == "daily_bar_target_and_stop_v1")


def _profile(records, environment, scope):
    enabled = [row for row in records if row.get("enabled") is True
               and row.get("environment") in (environment, "GLOBAL")
               and row.get("scope") in (scope, "GLOBAL")]
    for environment_key, scope_key in ((environment, scope), (environment, "GLOBAL"),
                                       ("GLOBAL", scope), ("GLOBAL", "GLOBAL")):
        candidates = [row for row in enabled if (row["environment"], row["scope"]) == (environment_key, scope_key)]
        if len(candidates) > 1:
            raise PolicyError("Ambiguous approved configuration for this environment and scope")
        if candidates:
            return candidates[0].get("config", {})
    raise PolicyError("No approved configuration for this environment")


def hydrate_config(raw, environment, reference_root, fixture=False):
    if not isinstance(raw, dict):
        raise PolicyError("Configuration must be an object")
    if "profiles" in raw:
        raw = _profile(raw["profiles"], environment, "PA")
    if raw.get("environment", environment) != environment:
        raise PolicyError("Configuration environment does not match the service")
    config = {**raw, "environment": environment}
    for key in ("operational", "technical", "publishing", "feedback", "strategy"):
        if not isinstance(config.get(key, {}), dict):
            raise PolicyError(f"Configuration section {key} must be an object")
    operational = config.get("operational", {})
    for key, (minimum, maximum, default) in LIMITS.items():
        value = operational.get(key, default)
        if type(value) is not int or not minimum <= value <= maximum:
            raise PolicyError(f"Operational setting {key} is outside supported bounds")
    config["operational"] = {**{key: rule[2] for key, rule in LIMITS.items()}, **operational}
    for retired in ("cashmeta_minimum_reports", "metaconsensus_score_threshold", "meta_risk_score_average"):
        if retired in operational or retired in config:
            raise PolicyError(f"Retired setting {retired}")
    configured_sources = config.get("sources", [])
    if not isinstance(configured_sources, list) or len(configured_sources) > 250:
        raise PolicyError("Invalid source registry")
    keys = set()
    sources = []
    for source in configured_sources:
        if not isinstance(source, dict):
            raise PolicyError("Source entries must be objects")
        if source.get("enabled") is not True:
            continue
        key = source.get("key")
        if not isinstance(key, str) or not key or len(key) > 100 or key in keys or source.get("domain") not in DOMAINS:
            raise PolicyError("Duplicate or invalid enabled source")
        if not isinstance(source.get("parser_key"), str):
            raise PolicyError("Enabled source lacks a parser key")
        if type(source.get("priority", 100)) is not int:
            raise PolicyError("Source priority must be an integer")
        keys.add(key)
        sources.append(source)
    config["sources"] = sorted(sources, key=lambda source: (source.get("priority", 100), source["key"]))
    prompts = {}
    models = config.get("models", {})
    configured_prompts = config.get("prompts", {})
    if not isinstance(models, dict) or not isinstance(configured_prompts, dict):
        raise PolicyError("Models and prompts must be keyed by role")
    for domain, filename in PROMPTS.items():
        model = models.get(domain, {})
        prompt = configured_prompts.get(domain, {})
        if not isinstance(model, dict) or not isinstance(prompt, dict):
            raise PolicyError(f"Invalid prompt or model configuration for {domain}")
        if (fixture or config.get("use_bundled_prompts") is True) and not prompt:
            content = (reference_root / "02_AI_PROMPTS" / filename).read_text(encoding="utf-8-sig")
            prompt = {"version": f"bundled:{digest(content)[:12]}", "approved": fixture or config.get("bundled_prompts_approved") is True, "content": content}
        if not approved(prompt) or not isinstance(prompt.get("content"), str) or not prompt["content"].strip():
            raise PolicyError(f"Approved prompt missing for {domain}")
        if not fixture and (not approved(model) or not model.get("endpoint") or not model.get("model")):
            raise PolicyError(f"Approved model missing for {domain}")
        if not fixture and model.get("prompt_version") and model["prompt_version"] != prompt["version"]:
            raise PolicyError(f"Model and prompt version mismatch for {domain}")
        timeout = model.get("timeout_seconds", 60)
        if type(timeout) is not int or not 1 <= timeout < config["operational"]["lease_seconds"] // 2:
            raise PolicyError(f"Model timeout must allow two calls within the task lease for {domain}")
        prompts[domain] = {"version": prompt["version"], "content": prompt["content"], "sha256": digest(prompt["content"])}
    config["prompts"] = prompts
    config["models"] = models
    config["configuration_sha256"] = digest({key: value for key, value in config.items() if key != "configuration_sha256"})
    return config


def load_config(environment, fixture):
    configured_path = os.environ.get("PA_CONFIG_PATH")
    if configured_path:
        return json.loads(Path(configured_path).read_text(encoding="utf-8-sig"))
    if fixture:
        path = ROOT / "fixtures/config.json"
        return {**json.loads(path.read_text(encoding="utf-8")), "environment": environment}
    return None


def schema_for(mode):
    def expand(node):
        if isinstance(node, list):
            return [expand(item) for item in node]
        if not isinstance(node, dict):
            return node
        reference = node.get("$ref")
        base = expand(_MODEL_SCHEMA["$defs"][reference.rsplit("/", 1)[1]]) if reference else {}
        return {**base, **{key: expand(value) for key, value in node.items() if key != "$ref"}}

    return expand(_MODEL_SCHEMA["$defs"][mode])


def refs_in(value):
    if isinstance(value, dict):
        if set(value) == {"type", "id", "revision"} and value.get("type") == "evidence":
            yield (value["id"], value["revision"])
        else:
            for child in value.values():
                yield from refs_in(child)
    elif isinstance(value, list):
        for child in value:
            yield from refs_in(child)


def validate_model(mode, response, payload):
    error = next(Draft202012Validator(schema_for(mode)).iter_errors(response), None)
    if error:
        path = ".".join(str(part) for part in error.absolute_path) or "response"
        raise PolicyError(f"Invalid {mode} response at {path}")
    if not set(refs_in(response)) <= set(refs_in(payload)):
        raise PolicyError("Model cited evidence outside its task scope")
    if mode in ("RISK_SCORE", "RISER_SCORE"):
        if (response["status"] == "SCORED") != (response["score"] is not None):
            raise PolicyError("Score status and numeric value disagree")
        if response["status"] == "SCORED" and not response["evidence"]:
            raise PolicyError("An accepted numerical score requires cited evidence")
    if mode == "DATAREPORT" and response["status"] == "USABLE" and not response["findings"]:
        raise PolicyError("A usable report requires a cited finding")
    if mode == "DEC_REVIEW" and (response["decision"] == "FOLLOW_UP") != bool(response["follow_up"]):
        raise PolicyError("DEC review and follow-up payload disagree")
    return response


def validate_setup(setup):
    if not setup:
        return False
    values = [setup[key] for key in ("stop", "entry_low", "entry_high", "target")]
    if not all(type(number) in (int, float) and math.isfinite(number) for number in values):
        return False
    stop, low, high, target = values
    return 0 < stop < low <= high < target and all(setup[key].strip() for key in ("invalidation", "derivation"))


def ranking(candidate):
    evidence = {"LIMITED": 0, "MODERATE": 1, "STRONG": 2}
    risk = {"HIGHER": 0, "MIXED": 1, "LOWER": 2}
    catalyst = {"UNCLEAR": 0, "SUPPORTED": 1, "WELL_SUPPORTED": 2}
    decision = candidate["decision"]
    return (-candidate["riser"]["score"], -evidence[decision["evidence_quality"]],
            -risk[decision["risk_preference"]], -decision["technical_score"],
            -catalyst[decision["catalyst_timing"]], candidate["instrument_id"])
