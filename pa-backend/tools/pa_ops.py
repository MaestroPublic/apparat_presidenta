"""Inspect PA state or recover durable work without running an external adapter."""

import argparse
import json
import os
from uuid import UUID

import psycopg

from pa.engine import RESEARCH_WORK
from pa.policy import DOMAINS, strings
from pa.publication import render_summary
from pa.store import Store


def stop_research(store, run_id, reason):
    reason = reason.strip()
    if not 1 <= len(reason) <= 500:
        raise ValueError("A short operator reason is required")
    with store.lock_run(run_id):
        run = store.get_run(run_id)
        if not run or run["phase"] in ("PUBLISHING", "CLOSED"):
            raise ValueError("Only an unfinished research run can be stopped")
        jobs = store.jobs(run_id)
        reports = {role: {"status": "FAILED", "reason": "Research stopped by operator before the report completed"}
                   for role in DOMAINS}
        for job in jobs:
            if job["kind"] != "DATAREPORT":
                continue
            role = job["input"]["role"]
            if job["status"] == "DONE" and job["result"]:
                reports[role] = {"status": job["result"]["status"], "report": job["result"]}
            elif job["status"] == "FAILED":
                reports[role] = {"status": "FAILED", "reason": job["error"]}
        summary = strings({"run_id": run_id, "cutoff": run["cutoff"], "coverage": "INCOMPLETE", "outcome": "RESEARCH_FAILED",
                           "reports": reports, "derived_analysis": None, "failure_reason": reason,
                           "configuration_sha256": run["config"].get("configuration_sha256"), "technical_service_outage": [],
                           "candidates": [], "signals": [], "selected_total": 0, "consumed_evidence": []})
        store.finalize(run_id, summary, render_summary(summary), "RESEARCH_FAILED", cancel_research=RESEARCH_WORK)
    return {"run_id": run_id, "outcome": "RESEARCH_FAILED", "phase": "PUBLISHING"}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("status", help="Read queues and recent operational problems")
    retry = commands.add_parser("retry-publication", help="Queue archive/mirror replay or lookup-only delivery repair")
    retry.add_argument("job_id", type=int)
    stop = commands.add_parser("stop-research", help="Fence a stuck run before publication and record a failed result")
    stop.add_argument("run_id", type=UUID)
    stop.add_argument("--reason", required=True)
    args = parser.parse_args(argv)
    dsn = os.getenv("PA_DATABASE_URL")
    if not dsn:
        parser.error("Set PA_DATABASE_URL with the provisioned PA runtime credential")
    store = Store(dsn)
    try:
        if args.command == "status":
            output = store.operational_status()
            if output["active_run"]:
                output["active_run"].pop("config", None)
        elif args.command == "retry-publication":
            if not 0 < args.job_id <= 2**63 - 1:
                raise ValueError("Invalid job ID")
            output = {"job_id": store.retry_publication(args.job_id)}
        else:
            output = stop_research(store, str(args.run_id), args.reason)
    except ValueError as error:
        parser.exit(1, f"{error}\n")
    except psycopg.Error:
        parser.exit(1, "PA database operation failed. Verify the connection and schema.\n")
    print(json.dumps(strings(output), ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
