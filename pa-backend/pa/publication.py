import re
from datetime import timedelta
from decimal import Decimal

from .policy import PolicyError, parse_time, strings


def plain(value, length=500):
    clean = " ".join(str(value).split())[:length]
    clean = re.sub(r"https?://\S+", "[source reference]", clean, flags=re.IGNORECASE)
    return clean.translate(str.maketrans({"@": "＠", "<": "‹", ">": "›", "`": "'", "[": "(", "]": ")", "*": "∗", "_": "＿", "~": "∼"}))


def line_for(signal):
    decision = signal["decision"]
    setup = decision["setup"]
    return (f"{signal['instrument_id']} • {signal['horizon_weeks']}w • riser {signal['riser']['score']} • "
            f"technical {decision['technical_score']} • entry {setup['entry_low']}–{setup['entry_high']} • "
            f"target {setup['target']} • stop {setup['stop']} • {plain(decision['reason'], 125)}")


def risk_summary(signal):
    return ", ".join(f"{domain} {score['score'] if score['score'] is not None else score['status']}"
                     for domain, score in signal["risk"].items())


def render_summary(summary):
    lines = ["# PA Setup Summary", "", f"Run {summary['run_id']}", f"Cutoff {summary['cutoff']}",
             f"Outcome {summary['outcome']}", f"Coverage {summary['coverage']}", "", "## CashMeta report participation", ""]
    for domain, report in summary["reports"].items():
        lines.append(f"- {domain} — {report['status']}")
        lines.extend(f"  - {plain(item)}" for item in report.get("report", {}).get("limitations", []))
    if summary["derived_analysis"]:
        lines.extend(["", "## MetaConsensus analysis", "", plain(summary["derived_analysis"], 12000)])
    if summary.get("failure_reason"):
        lines.extend(["", "Research stopped — " + plain(summary["failure_reason"], 1000)])
    if summary["technical_service_outage"]:
        lines.extend(["", "Technical input service outage affected " + ", ".join(summary["technical_service_outage"]) + "."])
    lines.extend(["", "## Selected setups", ""])
    if not summary["signals"]:
        lines.append("No qualifying setups were published.")
    for signal in summary["signals"]:
        decision = signal["decision"]
        setup = decision["setup"]
        refs = ", ".join(f"{ref['type']} {ref['id']} revision {ref['revision']}" for ref in decision["evidence"])
        lines.extend([f"### {signal['instrument_id']}", "", line_for(signal),
                      f"- Long thesis — {plain(signal['thesis'], 4000)}",
                      f"- Independent downside assessments — {risk_summary(signal)}",
                      f"- Research and technical comparison — {plain(decision['technical_comparison'], 4000)}",
                      f"- Evidence and catalyst timing — {decision['evidence_quality']}, {decision['catalyst_timing']}",
                      f"- Setup derivation — {plain(setup['derivation'], 4000)}",
                      f"- Invalidation — {plain(setup['invalidation'], 4000)}",
                      f"- References — {refs}", ""])
    lines.extend(["", "## Candidate dispositions", ""])
    for candidate in summary["candidates"]:
        decision = candidate["decision"]
        lines.append(f"- {candidate['instrument_id']} — {decision['disposition']} — {plain(decision['reason'])}")
    if summary["selected_total"] > len(summary["signals"]):
        lines.append(f"\n{summary['selected_total']} selected candidates were retained. The summary displays the first 50.")
    return "\n".join(lines) + "\n"


def chat_parts(summary, limit=3800):
    heading = f"PA {summary['outcome']} • {summary['coverage']} coverage\nRun {summary['run_id']}\n"
    if not summary["signals"]:
        return [heading + "No setups were published. See the run in Base44 for details."]
    messages = []
    text = heading
    for signal in summary["signals"]:
        decision = signal["decision"]
        refs = ", ".join(f"{ref['id']}/{ref['revision']}" for ref in decision["evidence"][:6])
        line = ("\n" + line_for(signal) + f"\nLong thesis: {plain(signal['thesis'], 220)}"
                f"\nRisk: {risk_summary(signal)}"
                f"\nCatalyst timing: {decision['catalyst_timing']}. Research and TA: {plain(decision['technical_comparison'], 180)}"
                f"\nInvalidation: {plain(decision['setup']['invalidation'], 140)}. Evidence: {refs}\n")
        if len((text + line).encode()) > limit and text != heading:
            messages.append(text)
            text = heading
        text += line
    messages.append(text)
    return messages


def evaluate_feedback(request, market):
    """Observe setup levels with the documented daily OHLCV evaluation policy."""
    start = parse_time(request["published_at"])
    end = start + timedelta(days=request["policy"]["horizon_days"])
    if market["interval"].lower() not in ("1d", "1day", "daily"):
        raise PolicyError("Feedback requires daily bars")
    if parse_time(market["observed_at"]) < end:
        raise PolicyError("Feedback input has not reached the evaluation horizon")
    complete = [bar for bar in market["bars"] if start < parse_time(bar["timestamp"]) <= end]
    coverage = market.get("coverage")
    covered = bool(coverage and parse_time(coverage["complete_from"]) <= start and parse_time(coverage["complete_through"]) >= end)
    setup = request["setup"]
    entry = False
    outcome = "NOT_ENTERED" if complete else "INCOMPLETE"
    for bar in complete:
        low, high = (Decimal(str(bar[field])) for field in ("low", "high"))
        touches_entry = not entry and low <= Decimal(str(setup["entry_high"])) and high >= Decimal(str(setup["entry_low"]))
        stop = low <= Decimal(str(setup["stop"]))
        target = high >= Decimal(str(setup["target"]))
        if touches_entry and (stop or target):
            outcome = "AMBIGUOUS_BAR"
            break
        if touches_entry:
            entry, outcome = True, "ENTERED_NO_EXIT"
        if entry and (stop or target):
            outcome = "AMBIGUOUS_BAR" if stop and target else "STOP_TOUCHED" if stop else "TARGET_TOUCHED"
            break
    if not covered and outcome not in ("AMBIGUOUS_BAR", "INCOMPLETE"):
        outcome = "INCOMPLETE_COVERAGE"
    return strings({"outcome": outcome, "policy": request["policy"], "window_start": start,
                    "window_end": end, "observation": {**market, "bars": complete},
                    "limitation": ("Daily bars do not reveal the order of events within a session." if covered
                                   else "The OHLCV input does not establish complete session coverage for the evaluation window.")})
