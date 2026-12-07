"""PostgreSQL persistence for the PA service."""

import hashlib
import json
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path
from uuid import UUID

import psycopg
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb


PHASES = (
    "REPORTS", "SYNTHESIS", "DIRECTED", "RISK", "RISER", "TECHNICAL",
    "FINALIZING", "PUBLISHING", "CLOSED",
)
DOMAINS = frozenset(("fed", "public", "timely", "insider"))
CONSUMING_OUTCOMES = frozenset(("NO_ACTIONABLE_SIGNAL", "SIGNALS_SELECTED", "RESEARCH_ONLY"))
MIGRATION_DIR = Path(__file__).resolve().parents[1] / "migrations"
MIGRATION_CHECKSUMS = {path.stem: hashlib.sha256(path.read_bytes()).hexdigest()
                       for path in MIGRATION_DIR.glob("[0-9]*_*.sql")}


class UnknownRun(LookupError):
    """The requested run was never admitted."""


class StaleLease(RuntimeError):
    """A worker no longer holds the task lease for a proposed write."""


def _canonical(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"), allow_nan=False)


def _hash(value):
    return hashlib.sha256(_canonical(value).encode("utf-8")).hexdigest()


def _at(value):
    if isinstance(value, str):
        value = datetime.fromisoformat(value.replace("Z", "+00:00"))
    if not isinstance(value, datetime) or value.utcoffset() is None:
        raise ValueError("A timestamp with an explicit timezone is required")
    return value.astimezone(timezone.utc)


def _ref(item_id, revision):
    return {"type": "evidence", "id": str(item_id), "revision": str(revision)}


def _ref_ids(ref):
    if ref.get("type") != "evidence":
        raise ValueError("Expected an evidence reference")
    ids = []
    for name in ("id", "revision"):
        value = ref[name]
        if not isinstance(value, str) or not value.isascii() or not value.isdecimal():
            raise ValueError("Evidence identifiers must be decimal strings")
        ident = int(value)
        if not 0 < ident <= 2**63 - 1 or str(ident) != value:
            raise ValueError("Invalid evidence identifier")
        ids.append(ident)
    return tuple(ids)


def _job(row):
    for key in ("id", "run_id", "lease_token"):
        if row.get(key) is not None:
            row[key] = str(row[key])
    return row


def _run(row):
    if row:
        for key in ("run_id", "request_id"):
            if row.get(key) is not None:
                row[key] = str(row[key])
        row["status"] = "ACCEPTED"
    return row


def _evidence(row):
    row["ref"] = _ref(row.pop("item_id"), row.pop("revision"))
    if row.get("collection_id") is not None:
        row["collection_id"] = str(row["collection_id"])
    if row.get("dec_key") is None:
        row.pop("dec_key", None)
    return row


_JOB = """
    id, run_id, kind, key, input, result, error, status, attempts, max_attempts,
    lease_token, lease_until, available_at
"""


class Store:
    def __init__(self, dsn):
        self.dsn = dsn

    def _connect(self, **kwargs):
        return psycopg.connect(self.dsn, row_factory=dict_row, connect_timeout=5, **kwargs)

    @contextmanager
    def transaction(self):
        with self._connect() as conn:
            yield conn

    @contextmanager
    def lock_run(self, run_id):
        """Serialize planning while allowing each persistent transition its own commit."""
        with self._connect(autocommit=True) as conn:
            conn.execute("SELECT pg_advisory_lock(hashtextextended(%s, 0))", (f"pa:run:{run_id}",))
            yield

    def ping(self):
        with self.transaction() as conn:
            found = {row["version"]: row["script_sha256"] for row in conn.execute(
                "SELECT version,script_sha256 FROM pa.schema_migrations")}
            return bool(MIGRATION_CHECKSUMS) and found == MIGRATION_CHECKSUMS

    def get_request(self, request_id):
        with self.transaction() as conn:
            return self._request_status(conn, request_id)

    def _request_status(self, conn, request_id):
        row = conn.execute(
            """SELECT q.request_id, q.updated_at AS request_updated_at, q.rejected, r.*
               FROM pa.requests q LEFT JOIN pa.runs r ON r.run_id = q.run_id
               WHERE q.request_id = %s""",
            (request_id,),
        ).fetchone()
        if row is None:
            return None
        if row.pop("rejected"):
            return {
                "request_id": str(request_id), "run_id": str(row["run_id"]) if row["run_id"] else None,
                "status": "REJECTED", "phase": "REJECTED", "outcome": None,
                "archive_status": None, "delivery_status": None,
                "updated_at": row["request_updated_at"],
            }
        if row["run_id"] is None:
            raise RuntimeError("A persisted accepted request has no run")
        row.pop("request_updated_at")
        return _run(row)

    def admit(self, request, configuration):
        request_id = UUID(str(request["request_id"]))
        cutoff = _at(request["requested_at"])
        with self.transaction() as conn:
            conn.execute("SELECT pg_advisory_xact_lock(hashtextextended('pa:admission', 0))")
            prior = self._request_status(conn, request_id)
            if prior:
                return prior
            if cutoff > conn.execute("SELECT clock_timestamp() AS now").fetchone()["now"]:
                raise ValueError("Run request is timestamped in the future")
            competing = conn.execute(
                """SELECT run_id FROM pa.runs WHERE closed_at IS NULL OR cutoff >= %s
                       OR (%s >= cutoff AND %s <= closed_at)
                   ORDER BY (closed_at IS NULL) DESC, cutoff DESC LIMIT 1""",
                (cutoff, cutoff, cutoff),
            ).fetchone()
            conn.execute(
                """INSERT INTO pa.requests (request_id, requested_at, requested_by, environment, run_id, rejected)
                   VALUES (%s,%s,%s,%s,%s,%s)""",
                (request_id, cutoff, request["requested_by"], request["environment"],
                 competing["run_id"] if competing else None, bool(competing)),
            )
            if competing:
                self._event(conn, competing["run_id"], "RUN_REQUEST_REJECTED", {"request_id": str(request_id)})
                return self._request_status(conn, request_id)
            run = conn.execute(
                """INSERT INTO pa.runs (request_id, cutoff, window_start, config)
                   VALUES (%s,%s,(SELECT cutoff FROM pa.watermark WHERE singleton),%s)
                   RETURNING run_id""",
                (request_id, cutoff, Jsonb(configuration)),
            ).fetchone()
            run_id = run["run_id"]
            conn.execute("UPDATE pa.requests SET run_id = %s WHERE request_id = %s", (run_id, request_id))
            self._pin_evidence(conn, run_id, max(0, int(configuration.get("historical_evidence_days", 0))))
            self._event(conn, run_id, "RUN_ADMITTED", {"request_id": str(request_id)})
            return self._request_status(conn, request_id)

    def _pin_evidence(self, conn, run_id, history_days):
        conn.execute(
            """WITH boundary AS (
                   SELECT cutoff, window_start FROM pa.runs WHERE run_id = %(run_id)s
               ), eligible AS (
                   SELECT DISTINCT ON (evidence.item_id)
                       evidence.item_id, evidence.revision, enrichment.analysis_id, evidence.observed_at
                   FROM pa.evidence_revisions evidence
                   JOIN pa.enrichments enrichment USING (revision)
                   JOIN pa.enrichment_publications publication USING (analysis_id)
                   CROSS JOIN boundary
                   WHERE publication.published_at <= boundary.cutoff AND evidence.observed_at <= boundary.cutoff
                   ORDER BY evidence.item_id, evidence.revision DESC, enrichment.analysis_id DESC
               )
               INSERT INTO pa.run_evidence (run_id,item_id,revision,analysis_id,tag)
               SELECT %(run_id)s, eligible.item_id, eligible.revision, eligible.analysis_id,
                   CASE
                     WHEN consumption.analysis_id IS NOT NULL THEN 'HISTORICAL'
                     WHEN EXISTS (
                       SELECT 1 FROM pa.run_evidence old
                       JOIN pa.runs failed ON failed.run_id = old.run_id
                       WHERE old.analysis_id = eligible.analysis_id
                         AND failed.outcome IN ('RESEARCH_FAILED','INSUFFICIENT_REPORTS')
                     ) THEN 'REPLAY'
                     WHEN eligible.observed_at <= boundary.window_start THEN 'BACKLOG'
                     ELSE 'NEW'
                   END
               FROM eligible CROSS JOIN boundary
               LEFT JOIN pa.evidence_consumptions consumption USING (analysis_id)
               WHERE consumption.analysis_id IS NULL OR (
                   %(days)s > 0 AND eligible.observed_at >= boundary.cutoff - make_interval(days=>%(days)s)
               )""",
            {"run_id": run_id, "days": history_days},
        )

    def active_run(self):
        with self.transaction() as conn:
            return _run(conn.execute("SELECT * FROM pa.runs WHERE closed_at IS NULL").fetchone())

    def run_ids(self):
        with self.transaction() as conn:
            return [str(row["run_id"]) for row in conn.execute("SELECT run_id FROM pa.runs WHERE closed_at IS NULL")]

    def get_run(self, run_id):
        with self.transaction() as conn:
            return _run(conn.execute("SELECT * FROM pa.runs WHERE run_id = %s", (run_id,)).fetchone())

    def set_phase(self, run_id, phase):
        if phase not in PHASES[1:-2]:
            raise ValueError("Phase must be an intermediate phase")
        with self.transaction() as conn:
            row = conn.execute("SELECT phase FROM pa.runs WHERE run_id = %s FOR UPDATE", (run_id,)).fetchone()
            if row is None:
                raise UnknownRun(run_id)
            if row["phase"] == phase:
                return
            if PHASES.index(phase) != PHASES.index(row["phase"]) + 1:
                raise ValueError(f"Invalid phase transition {row['phase']} to {phase}")
            conn.execute("UPDATE pa.runs SET phase = %s, updated_at = clock_timestamp() WHERE run_id = %s", (phase, run_id))
            self._event(conn, run_id, "PHASE_CHANGED", {"phase": phase})

    def record_collection(self, key, source_key, observed_at, response, error=None, domain=None, is_directed=False):
        when = _at(observed_at)
        with self.transaction() as conn:
            row = conn.execute(
                """INSERT INTO pa.collections (key,source_key,domain,is_directed,observed_at,response,error)
                   VALUES (%s,%s,%s,%s,%s,%s,%s) ON CONFLICT (key) DO NOTHING RETURNING collection_id""",
                (key, source_key, domain, is_directed, when, Jsonb(response), error),
            ).fetchone()
            if row is None:
                row = conn.execute("SELECT collection_id, source_key FROM pa.collections WHERE key = %s", (key,)).fetchone()
                if row["source_key"] != source_key:
                    raise ValueError("Collection key is already assigned to another source")
            return str(row["collection_id"])

    def collection_coverage(self, domain, cutoff):
        with self.transaction() as conn:
            return conn.execute(
                """SELECT DISTINCT ON (source_key) source_key,observed_at,error,
                          count(*) OVER (PARTITION BY source_key) AS attempt_count,
                          count(*) FILTER(WHERE error IS NULL) OVER (PARTITION BY source_key) AS success_count
                   FROM pa.collections
                   WHERE domain = %(domain)s AND observed_at <= %(cutoff)s AND recorded_at <= %(cutoff)s AND NOT is_directed
                   ORDER BY source_key,observed_at DESC,collection_id DESC""",
                {"domain": domain, "cutoff": _at(cutoff)},
            ).fetchall()

    def _check_lease(self, conn, lease):
        if lease is not None and not conn.execute(
            """SELECT id FROM pa.jobs
               WHERE id = %s AND lease_token = %s AND status = 'LEASED' AND lease_until > clock_timestamp()
               FOR UPDATE""", lease
        ).fetchone():
            raise StaleLease("The task lease has expired or was replaced")

    def put_evidence(self, source_key, domain, item, observed_at, collection_id=None, run_id=None, dec_key=None, lease=None):
        external_id = item.get("external_id")
        if domain not in DOMAINS or not source_key or not isinstance(external_id, str) or not external_id.strip():
            raise ValueError("Evidence requires source, domain, and source-native external_id")
        if bool(run_id) != bool(dec_key):
            raise ValueError("Directed evidence requires both run_id and dec_key")
        payload = item.get("payload", {key: value for key, value in item.items() if key != "external_id"})
        if not isinstance(payload, dict):
            raise ValueError("Evidence payload must be an object")
        when = _at(observed_at)
        digest = _hash(payload)
        with self.transaction() as conn:
            self._check_lease(conn, lease)
            conn.execute(
                "SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))",
                (f"pa:evidence:{_canonical([source_key, external_id])}",),
            )
            conn.execute(
                """INSERT INTO pa.evidence_items (source_key,external_id,domain)
                   VALUES (%s,%s,%s) ON CONFLICT (source_key,external_id) DO NOTHING""",
                (source_key, external_id, domain),
            )
            identity = conn.execute(
                """SELECT id, domain FROM pa.evidence_items
                   WHERE source_key = %s AND external_id = %s""",
                (source_key, external_id),
            ).fetchone()
            if identity["domain"] != domain:
                raise ValueError("Evidence identity is already assigned to another domain")
            item_id = identity["id"]
            latest = conn.execute(
                """SELECT revision,content_hash FROM pa.evidence_revisions
                   WHERE item_id = %s ORDER BY revision DESC LIMIT 1""",
                (item_id,),
            ).fetchone()
            if latest is not None and latest["content_hash"] == digest:
                revision = latest["revision"]
            else:
                revision = conn.execute(
                    """INSERT INTO pa.evidence_revisions (item_id,collection_id,observed_at,payload,content_hash)
                       VALUES (%s,%s,%s,%s,%s) RETURNING revision""",
                    (item_id, collection_id, when, Jsonb(payload), digest),
                ).fetchone()["revision"]
            if collection_id is not None:
                conn.execute(
                    """INSERT INTO pa.evidence_observations (revision,collection_id,observed_at)
                       VALUES (%s,%s,%s) ON CONFLICT DO NOTHING""", (revision, collection_id, when)
                )
            if run_id:
                self._link_dec_evidence(conn, run_id, dec_key, item_id, revision)
            return _ref(item_id, revision)

    def enrich_evidence(self, ref, analysis, lease=None):
        item_id, revision = _ref_ids(ref)
        digest = _hash(analysis)
        with self.transaction() as conn:
            self._check_lease(conn, lease)
            # Readers only use an enrichment after the publication marker exists.
            revision_row = conn.execute(
                """SELECT revision FROM pa.evidence_revisions
                   WHERE revision = %s AND item_id = %s""", (revision, item_id)
            ).fetchone()
            if revision_row is None:
                raise LookupError("Evidence revision does not exist")
            conn.execute("SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))", (f"pa:enrich:{revision}",))
            latest = conn.execute(
                """SELECT analysis_id, analysis_hash FROM pa.enrichments
                   WHERE revision = %s ORDER BY analysis_id DESC LIMIT 1""", (revision,)
            ).fetchone()
            if latest and latest["analysis_hash"] == digest:
                analysis_id = latest["analysis_id"]
            else:
                analysis_id = conn.execute(
                    """INSERT INTO pa.enrichments (revision,analysis,analysis_hash)
                       VALUES (%s,%s,%s) RETURNING analysis_id""",
                    (revision, Jsonb(analysis), digest),
                ).fetchone()["analysis_id"]
        with self.transaction() as conn:
            self._check_lease(conn, lease)
            conn.execute(
                "INSERT INTO pa.enrichment_publications (analysis_id) VALUES (%s) ON CONFLICT DO NOTHING",
                (analysis_id,),
            )
        return str(analysis_id)

    def get_evidence(self, ref):
        item_id, revision = _ref_ids(ref)
        with self.transaction() as conn:
            row = conn.execute(
                """SELECT e.item_id,e.revision,i.source_key,i.domain,i.external_id,e.payload,e.observed_at,
                          e.collection_id,c.is_directed,latest.analysis
                   FROM pa.evidence_revisions e JOIN pa.evidence_items i ON i.id = e.item_id
                   LEFT JOIN pa.collections c ON c.collection_id = e.collection_id
                   LEFT JOIN LATERAL (
                       SELECT a.analysis FROM pa.enrichments a JOIN pa.enrichment_publications p USING (analysis_id)
                       WHERE a.revision = e.revision ORDER BY a.analysis_id DESC LIMIT 1
                   ) latest ON true WHERE e.item_id = %s AND e.revision = %s""",
                (item_id, revision),
            ).fetchone()
            return _evidence(row) if row else None

    def evidence(self, run_id, domain=None, limit=None, ordinary=False):
        with self.transaction() as conn:
            rows = conn.execute(
                """SELECT m.item_id,m.revision,m.tag,m.dec_key,i.source_key,i.domain,i.external_id,e.payload,
                          e.observed_at,e.collection_id,c.is_directed,a.analysis
                   FROM pa.run_evidence m JOIN pa.evidence_items i ON i.id = m.item_id
                   JOIN pa.evidence_revisions e ON e.revision = m.revision
                   LEFT JOIN pa.collections c ON c.collection_id = e.collection_id
                   LEFT JOIN pa.enrichments a ON a.analysis_id = m.analysis_id
                   WHERE m.run_id = %(run_id)s AND (%(domain)s::text IS NULL OR i.domain = %(domain)s)
                     AND (NOT %(ordinary)s OR m.tag <> 'DEC')
                   ORDER BY CASE m.tag WHEN 'REPLAY' THEN 0 WHEN 'BACKLOG' THEN 1 WHEN 'NEW' THEN 2
                                       WHEN 'DEC' THEN 3 ELSE 4 END,
                            CASE WHEN m.tag IN ('REPLAY','BACKLOG') THEN e.observed_at END,
                            e.observed_at DESC,m.membership_id
                   LIMIT %(limit)s""",
                {"run_id": run_id, "domain": domain, "ordinary": ordinary, "limit": limit},
            ).fetchall()
            return [_evidence(row) for row in rows]

    def background_evidence(self, limit):
        with self.transaction() as conn:
            rows = conn.execute(
                """SELECT e.item_id,e.revision,i.source_key,i.domain,e.payload,e.observed_at
                   FROM pa.evidence_revisions e JOIN pa.evidence_items i ON i.id = e.item_id
                   WHERE NOT EXISTS (
                       SELECT 1 FROM pa.enrichments a JOIN pa.enrichment_publications p USING (analysis_id)
                       WHERE a.revision = e.revision
                   ) AND NOT EXISTS (
                       SELECT 1 FROM pa.jobs scheduled WHERE scheduled.key = 'enrich:' || e.item_id || ':' || e.revision
                   ) ORDER BY e.revision LIMIT %s""",
                (limit,),
            ).fetchall()
            return [_evidence(row) for row in rows]

    def link_dec_evidence(self, run_id, dec_key, ref):
        with self.transaction() as conn:
            self._link_dec_evidence(conn, run_id, dec_key, *_ref_ids(ref))

    def _link_dec_evidence(self, conn, run_id, dec_key, item_id, revision):
        conn.execute(
            """INSERT INTO pa.run_evidence (run_id,item_id,revision,analysis_id,tag,dec_key)
               VALUES (%s,%s,%s,(
                   SELECT a.analysis_id FROM pa.enrichments a JOIN pa.enrichment_publications p USING (analysis_id)
                   WHERE a.revision = %s ORDER BY a.analysis_id DESC LIMIT 1
               ),'DEC',%s) ON CONFLICT (run_id,revision,dec_key) DO NOTHING""",
            (run_id, item_id, revision, revision, dec_key),
        )

    def save_configuration(self, environment, config):
        with self.transaction() as conn:
            conn.execute(
                """INSERT INTO pa.configurations (environment,config) VALUES (%s,%s)
                   ON CONFLICT (environment) DO UPDATE SET config = EXCLUDED.config,
                   updated_at = clock_timestamp() WHERE pa.configurations.config IS DISTINCT FROM EXCLUDED.config""",
                (environment, Jsonb(config)),
            )

    def current_configuration(self, environment):
        with self.transaction() as conn:
            row = conn.execute("SELECT config FROM pa.configurations WHERE environment = %s", (environment,)).fetchone()
            return row["config"] if row else None

    def enqueue(self, kind, key, input, run_id=None, max_attempts=3, available_at=None, retain_existing=False):
        with self.transaction() as conn:
            return self._enqueue(conn, kind, key, input, run_id, max_attempts, available_at, retain_existing)

    def _enqueue(self, conn, kind, key, input, run_id, max_attempts, available_at=None, retain_existing=False):
        row = conn.execute(
            """INSERT INTO pa.jobs (run_id,kind,key,input,max_attempts,available_at)
               VALUES (%s,%s,%s,%s,%s,coalesce(%s,clock_timestamp()))
               ON CONFLICT (key) DO NOTHING RETURNING id""",
            (run_id, kind, key, Jsonb(input), max_attempts, _at(available_at) if available_at else None),
        ).fetchone()
        if row is None:
            row = conn.execute("SELECT id,run_id,kind,input FROM pa.jobs WHERE key = %s", (key,)).fetchone()
            old_run = str(row["run_id"]) if row["run_id"] else None
            if (row["kind"], old_run) != (kind, str(run_id) if run_id else None) or (
                not retain_existing and row["input"] != input
            ):
                raise ValueError(f"Job key {key!r} is already bound to different work")
        return str(row["id"])

    def jobs(self, run_id):
        with self.transaction() as conn:
            return [_job(row) for row in conn.execute(
                f"SELECT {_JOB} FROM pa.jobs WHERE run_id = %s ORDER BY id", (run_id,)
            )]

    def operational_status(self):
        with self.transaction() as conn:
            active = _run(conn.execute("SELECT * FROM pa.runs WHERE closed_at IS NULL").fetchone())
            collection = conn.execute(
                """SELECT DISTINCT ON (source_key) source_key, domain, observed_at,
                          error IS NULL AS last_attempt_succeeded,
                          max(observed_at) FILTER (WHERE error IS NULL) OVER (PARTITION BY source_key) AS last_success_at
                   FROM pa.collections WHERE NOT is_directed
                   ORDER BY source_key, observed_at DESC, collection_id DESC"""
            ).fetchall()
            backlog = conn.execute(
                """SELECT count(*) AS count, min(e.observed_at) AS oldest_observed_at
                   FROM pa.evidence_revisions e WHERE NOT EXISTS (
                       SELECT 1 FROM pa.enrichments a JOIN pa.enrichment_publications p USING (analysis_id)
                       WHERE a.revision = e.revision)"""
            ).fetchone()
            jobs = conn.execute(
                """SELECT kind, status, count(*) AS count,
                          count(*) FILTER (WHERE lease_until <= clock_timestamp()) AS expired_leases
                   FROM pa.jobs WHERE status IN ('READY','LEASED')
                       OR (status = 'FAILED' AND finished_at > clock_timestamp() - interval '24 hours')
                   GROUP BY kind,status ORDER BY kind,status"""
            ).fetchall()
            failures = conn.execute(
                """SELECT fault.id::text AS job_id, fault.run_id, fault.kind, fault.finished_at
                   FROM pa.jobs fault WHERE fault.status = 'FAILED'
                       AND fault.kind IN ('ARCHIVE','MIRROR','DELIVER','DELIVERY_RECEIPT')
                       AND NOT EXISTS (SELECT 1 FROM pa.jobs repair WHERE repair.key = 'repair:' || fault.id)
                   ORDER BY fault.finished_at DESC, fault.id DESC LIMIT 50"""
            ).fetchall()
            return {"active_run": active, "collection": collection, "enrichment_backlog": backlog,
                    "jobs": jobs, "publication_failures": failures}

    def retry_publication(self, job_id):
        job_id = int(job_id)
        if not 0 < job_id <= 2**63 - 1:
            raise ValueError("Invalid job ID")
        with self.transaction() as conn:
            conn.execute("SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))", (f"pa:repair:{job_id}",))
            job = conn.execute(
                """SELECT j.kind,j.input,j.status,j.run_id,j.max_attempts,r.phase
                   FROM pa.jobs j LEFT JOIN pa.runs r USING (run_id) WHERE j.id = %s""", (job_id,)
            ).fetchone()
            if not job or job["status"] != "FAILED" or job["kind"] not in {"ARCHIVE", "MIRROR", "DELIVER", "DELIVERY_RECEIPT"}:
                raise ValueError("A terminal failed publication job is required")
            if job["phase"] != "CLOSED" and job["kind"] != "MIRROR":
                raise ValueError("Wait for the run to close before repairing archive or delivery status")
            kind = "DELIVERY_RECEIPT" if job["kind"] == "DELIVER" else job["kind"]
            key = f"repair:{job_id}"
            existing = conn.execute("SELECT id FROM pa.jobs WHERE key = %s", (key,)).fetchone()
            if existing:
                return str(existing["id"])
            repair_id = self._enqueue(conn, kind, key, job["input"], job["run_id"], job["max_attempts"])
            self._event(conn, job["run_id"], "PUBLICATION_REPAIR_QUEUED", {"original_job": str(job_id), "job_id": repair_id})
            return repair_id

    def claim_jobs(self, kinds, limit, lease_seconds):
        kinds = sorted(set(kinds))
        if not kinds or limit < 1:
            return []
        if lease_seconds <= 0:
            raise ValueError("Lease duration must be positive")
        with self.transaction() as conn:
            conn.execute(
                "SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))",
                (f"pa:claims:{_canonical(kinds)}",),
            )
            conn.execute(
                """UPDATE pa.jobs SET status = 'FAILED', lease_token = NULL, lease_until = NULL,
                          error = 'Lease expired after the last allowed attempt', finished_at = clock_timestamp()
                   WHERE kind = ANY(%s) AND status = 'LEASED' AND lease_until <= clock_timestamp()
                       AND attempts >= max_attempts""",
                (kinds,),
            )
            leased = conn.execute(
                """SELECT count(*) FROM pa.jobs
                   WHERE status = 'LEASED' AND lease_until > clock_timestamp() AND kind = ANY(%s)""", (kinds,)
            ).fetchone()["count"]
            capacity = limit - leased
            if capacity <= 0:
                return []
            job_columns = ", ".join(f"target.{column.strip()}" for column in _JOB.split(","))
            rows = conn.execute(
                f"""WITH available AS (
                       SELECT id FROM pa.jobs
                       WHERE kind = ANY(%s) AND attempts < max_attempts
                         AND ((status = 'READY' AND available_at <= clock_timestamp())
                           OR (status = 'LEASED' AND lease_until <= clock_timestamp()))
                       ORDER BY available_at,id LIMIT %s FOR UPDATE SKIP LOCKED
                   ) UPDATE pa.jobs target SET status = 'LEASED', attempts = target.attempts + 1,
                         lease_token = gen_random_uuid(), lease_until = clock_timestamp() + make_interval(secs=>%s)
                     FROM available WHERE target.id = available.id RETURNING {job_columns}""",
                (kinds, capacity, lease_seconds),
            ).fetchall()
            return [_job(row) for row in rows]

    def renew_job(self, id, token, lease_seconds):
        if lease_seconds <= 0:
            raise ValueError("Lease duration must be positive")
        with self.transaction() as conn:
            update = conn.execute(
                """UPDATE pa.jobs SET lease_until = greatest(lease_until,clock_timestamp() + make_interval(secs=>%s))
                   WHERE id = %s AND lease_token = %s AND status = 'LEASED' AND lease_until > clock_timestamp()""",
                (lease_seconds, id, token),
            )
            return update.rowcount == 1

    def complete_job(self, id, token, result=None, error=None, retry_delay=None):
        if retry_delay is not None and retry_delay < 0:
            raise ValueError("Retry delay must be nonnegative")
        with self.transaction() as conn:
            row = conn.execute(
                """SELECT run_id, kind, key, attempts, max_attempts FROM pa.jobs
                   WHERE id = %s AND lease_token = %s AND status = 'LEASED'
                      AND lease_until > clock_timestamp() FOR UPDATE""",
                (id, token),
            ).fetchone()
            if row is None:
                return False
            retry = error is not None and retry_delay is not None and row["attempts"] < row["max_attempts"]
            status = "READY" if retry else "FAILED" if error is not None else "DONE"
            marked = conn.execute(
                """UPDATE pa.jobs SET status = %(status)s, result = %(result)s, error = %(error)s,
                          lease_token = NULL, lease_until = NULL,
                          finished_at = CASE WHEN %(status)s = 'READY' THEN NULL ELSE clock_timestamp() END,
                          available_at = CASE WHEN %(status)s = 'READY'
                            THEN clock_timestamp() + make_interval(secs=>%(delay)s) ELSE available_at END
                   WHERE id = %(id)s AND lease_until > clock_timestamp()""",
                {"status": status, "result": Jsonb(result) if result is not None and not retry else None,
                 "error": error, "delay": retry_delay or 0, "id": id},
            )
            if not marked.rowcount:
                return False
            if row["run_id"] is not None:
                self._event(conn, row["run_id"], "JOB_RESOLVED", {"id": str(id), "status": status, "kind": row["kind"]})
                if status == "DONE" and row["key"].startswith("repair:") and result:
                    self._record_publication_repair(conn, row, id, result)
            return True

    def _record_publication_repair(self, conn, job, job_id, result):
        if job["kind"] == "ARCHIVE" and result.get("manifest"):
            changed = conn.execute(
                """UPDATE pa.runs SET archive_status = 'SAVED', updated_at = clock_timestamp()
                   WHERE run_id = %s AND phase = 'CLOSED' AND archive_status = 'FAILED'
                   RETURNING run_id,request_id,phase,outcome,delivery_status,archive_status,updated_at""", (job["run_id"],)
            ).fetchone()
        elif job["kind"] == "DELIVERY_RECEIPT" and result.get("confirmed") is True:
            changed = conn.execute(
                """UPDATE pa.runs SET delivery_status = 'SENT', updated_at = clock_timestamp()
                   WHERE run_id = %s AND phase = 'CLOSED' AND delivery_status IN ('UNCERTAIN','FAILED')
                   RETURNING run_id,request_id,phase,outcome,delivery_status,archive_status,updated_at""", (job["run_id"],)
            ).fetchone()
        else:
            return
        if changed:
            self._queue_state_mirror(conn, changed, f"mirror:repair:{job_id}", job["max_attempts"])

    def ensure_candidate(self, run_id, key, research):
        with self.transaction() as conn:
            conn.execute(
                """INSERT INTO pa.candidates (run_id,key,research) VALUES (%s,%s,%s)
                   ON CONFLICT (run_id,key) DO UPDATE SET research = EXCLUDED.research
                   WHERE pa.candidates.research IS DISTINCT FROM EXCLUDED.research""",
                (run_id, key, Jsonb(research)),
            )

    def save_dec(self, run_id, key, candidate_key, request, parent_key=None):
        with self.transaction() as conn:
            row = conn.execute(
                "SELECT candidate_key,parent_key,request FROM pa.directed_research WHERE run_id = %s AND key = %s FOR UPDATE",
                (run_id, key),
            ).fetchone()
            if row:
                if (row["candidate_key"], row["parent_key"], row["request"]) != (candidate_key, parent_key, request):
                    raise ValueError("Directed research key is already bound to different work")
                return
            conn.execute(
                "INSERT INTO pa.directed_research (run_id,key,candidate_key,parent_key,request) VALUES (%s,%s,%s,%s,%s)",
                (run_id, key, candidate_key, parent_key, Jsonb(request)),
            )
            self._event(conn, run_id, "DEC_REQUESTED", {"key": key, "parent_key": parent_key})

    def complete_dec(self, run_id, key, result=None, review=None):
        with self.transaction() as conn:
            row = conn.execute(
                "SELECT result,review FROM pa.directed_research WHERE run_id = %s AND key = %s FOR UPDATE", (run_id, key)
            ).fetchone()
            if row is None:
                raise LookupError("Directed research request does not exist")
            clear = {"result": result, "review": review}
            for field, value in clear.items():
                if value is not None and row[field] is not None and row[field] != value:
                    raise ValueError(f"Directed research {field} is immutable once recorded")
            conn.execute(
                """UPDATE pa.directed_research SET result = coalesce(result,%s), review = coalesce(review,%s)
                   WHERE run_id = %s AND key = %s""",
                (Jsonb(result) if result is not None else None, Jsonb(review) if review is not None else None,
                 run_id, key),
            )

    def init_risk(self, run_id, key, outcomes):
        if set(outcomes) != DOMAINS or any(type(allowed) is not bool for allowed in outcomes.values()):
            raise ValueError("Report eligibility is required for all four CashMeta domains")
        with self.transaction() as conn:
            if conn.execute(
                "SELECT key FROM pa.candidates WHERE run_id = %s AND key = %s FOR UPDATE", (run_id, key)
            ).fetchone() is None:
                raise LookupError("Candidate does not exist")
            existing = {row["agent"] for row in conn.execute(
                "SELECT agent FROM pa.scores WHERE run_id = %s AND candidate_key = %s", (run_id, key)
            )}
            for agent, eligible in outcomes.items():
                if agent in existing:
                    continue
                status = "PENDING" if eligible else "NOT_ELIGIBLE"
                rationale = None if eligible else "The CashMeta did not produce a usable DataReport."
                conn.execute(
                    """INSERT INTO pa.scores (run_id,candidate_key,agent,status,rationale)
                       VALUES (%s,%s,%s,%s,%s)""", (run_id, key, agent, status, rationale)
                )

    def _risk(self, conn, run_id, key, agent):
        return conn.execute(
            """SELECT status,score,rationale,attempt FROM pa.scores
               WHERE run_id = %s AND candidate_key = %s AND agent = %s FOR UPDATE""",
            (run_id, key, agent),
        ).fetchone()

    def save_risk(self, run_id, key, agent, status, score=None, rationale=None, attempt=1):
        if status not in {"SCORED", "UNAVAILABLE", "FAILED"}:
            raise ValueError("Expected a terminal risk-scoring response")
        if status == "SCORED" and (type(score) is not int or not 0 <= score <= 100):
            raise ValueError("A numerical risk score must be an integer from 0 to 100")
        with self.transaction() as conn:
            row = self._risk(conn, run_id, key, agent)
            if row == {"status": status, "score": score, "rationale": rationale, "attempt": attempt}:
                return True
            if row is None or row["status"] != "PENDING" or row["attempt"] != attempt:
                return False
            conn.execute(
                """UPDATE pa.scores SET status = %s, score = %s, rationale = %s, updated_at = clock_timestamp()
                   WHERE run_id = %s AND candidate_key = %s AND agent = %s""",
                (status, score, rationale, run_id, key, agent),
            )
            return True

    def redispatch_risk(self, run_id, key, agent, attempt=2):
        with self.transaction() as conn:
            row = self._risk(conn, run_id, key, agent)
            if row is None:
                return False
            if row["attempt"] == attempt:
                return True
            if row["status"] != "UNAVAILABLE" or row["attempt"] + 1 != attempt:
                return False
            updated = conn.execute(
                """UPDATE pa.scores SET status = 'PENDING', rationale = NULL, attempt = %s, updated_at = clock_timestamp()
                   WHERE run_id = %s AND candidate_key = %s AND agent = %s
                     AND EXISTS (SELECT 1 FROM pa.candidates WHERE run_id = %s AND key = %s AND risk_closed_at IS NULL)""",
                (attempt, run_id, key, agent, run_id, key),
            )
            if updated.rowcount:
                self._event(conn, run_id, "RISK_REDISPATCHED", {"key": key, "agent": agent, "attempt": attempt})
            return bool(updated.rowcount)

    def close_risk(self, run_id, key):
        with self.transaction() as conn:
            conn.execute(
                """UPDATE pa.candidates SET risk_closed_at = clock_timestamp()
                   WHERE run_id = %s AND key = %s AND risk_closed_at IS NULL""",
                (run_id, key),
            )

    def accept_riser(self, run_id, key, score):
        if type(score) is not int or not 0 <= score <= 100:
            raise ValueError("A riser score must be an integer from 0 to 100")
        with self.transaction() as conn:
            row = conn.execute(
                "SELECT riser_score FROM pa.candidates WHERE run_id = %s AND key = %s FOR UPDATE", (run_id, key)
            ).fetchone()
            if row is None:
                raise LookupError("Candidate does not exist")
            if row["riser_score"] == score:
                return
            conn.execute("UPDATE pa.candidates SET riser_score = %s WHERE run_id = %s AND key = %s", (score, run_id, key))

    def _event(self, conn, run_id, kind, payload):
        conn.execute("INSERT INTO pa.events (run_id,kind,payload) VALUES (%s,%s,%s)", (run_id, kind, Jsonb(payload)))

    def finalize(self, run_id, summary, markdown, outcome, cancel_research=()):
        digest = _hash(summary)
        with self.transaction() as conn:
            if cancel_research:
                conn.execute(
                    """UPDATE pa.jobs SET status = 'FAILED', finished_at = clock_timestamp(), lease_token = NULL,
                              lease_until = NULL, error = 'RESEARCH_STOPPED_BY_OPERATOR'
                       WHERE run_id = %s AND status IN ('READY','LEASED') AND kind = ANY(%s)
                         AND EXISTS (SELECT 1 FROM pa.runs WHERE run_id = %s AND phase NOT IN ('PUBLISHING','CLOSED'))""",
                    (run_id, list(cancel_research), run_id),
                )
            run = conn.execute(
                "SELECT cutoff,phase,outcome FROM pa.runs WHERE run_id = %s FOR UPDATE", (run_id,)
            ).fetchone()
            if run is None:
                raise UnknownRun(run_id)
            if run["phase"] in {"PUBLISHING", "CLOSED"}:
                existing = conn.execute("SELECT sha256,markdown FROM pa.artifacts WHERE run_id = %s", (run_id,)).fetchone()
                if (existing["sha256"], existing["markdown"], run["outcome"]) != (digest, markdown, outcome):
                    raise ValueError("Finalized artifacts and outcome are immutable")
                return digest
            if outcome in CONSUMING_OUTCOMES and run["phase"] != "FINALIZING":
                raise ValueError("Research must finish before a successful outcome can be finalized")
            conn.execute(
                """INSERT INTO pa.artifacts (run_id,summary,markdown,sha256) VALUES (%s,%s,%s,%s)""",
                (run_id, Jsonb(summary), markdown, digest),
            )
            conn.execute(
                """UPDATE pa.runs SET phase = 'PUBLISHING', outcome = %s, finalized_at = clock_timestamp(),
                          updated_at = clock_timestamp() WHERE run_id = %s""",
                (outcome, run_id),
            )
            if outcome in CONSUMING_OUTCOMES:
                consumed = [{"item_id": item_id, "revision": revision}
                            for item_id, revision in map(_ref_ids, summary.get("consumed_evidence", []))]
                conn.execute(
                    """INSERT INTO pa.evidence_consumptions (analysis_id,run_id)
                       SELECT DISTINCT matched.analysis_id,matched.run_id FROM pa.run_evidence matched
                       JOIN jsonb_to_recordset(%s) consumed(item_id bigint,revision bigint)
                         ON consumed.item_id = matched.item_id AND consumed.revision = matched.revision
                       WHERE matched.run_id = %s AND matched.tag IN ('NEW','BACKLOG','REPLAY')
                       ON CONFLICT (analysis_id) DO NOTHING""", (Jsonb(consumed), run_id)
                )
                conn.execute(
                    """INSERT INTO pa.watermark (cutoff) VALUES (%s)
                       ON CONFLICT (singleton) DO UPDATE SET cutoff = greatest(pa.watermark.cutoff,EXCLUDED.cutoff)""",
                    (run["cutoff"],),
                )
            self._event(conn, run_id, "RESEARCH_FINALIZED", {"outcome": outcome, "sha256": digest})
            return digest

    def summary(self, run_id):
        with self.transaction() as conn:
            return conn.execute(
                "SELECT summary,markdown,sha256,created_at FROM pa.artifacts WHERE run_id = %s", (run_id,)
            ).fetchone()

    def close_run(self, run_id, delivery_status, archive_status, mirror_max_attempts=None):
        if delivery_status not in {"SENT", "SKIPPED", "FAILED", "UNCERTAIN"} or archive_status not in {"SAVED", "FAILED"}:
            raise ValueError("Cannot close a run before delivery and archive outcomes are known")
        with self.transaction() as conn:
            row = conn.execute(
                "SELECT phase,delivery_status,archive_status FROM pa.runs WHERE run_id = %s FOR UPDATE", (run_id,)
            ).fetchone()
            if row is None:
                raise UnknownRun(run_id)
            if row["phase"] == "CLOSED":
                if (row["delivery_status"], row["archive_status"]) != (delivery_status, archive_status):
                    raise ValueError("Run is already closed with different publication outcomes")
                return
            if row["phase"] != "PUBLISHING":
                raise ValueError("Research must be finalized before closing")
            closed = conn.execute(
                """UPDATE pa.runs SET phase = 'CLOSED', delivery_status = %s, archive_status = %s,
                          closed_at = clock_timestamp(), updated_at = clock_timestamp() WHERE run_id = %s
                   RETURNING request_id,run_id,phase,outcome,delivery_status,archive_status,updated_at""",
                (delivery_status, archive_status, run_id),
            ).fetchone()
            if mirror_max_attempts is not None:
                self._queue_state_mirror(conn, closed, f"mirror:closed:{run_id}", mirror_max_attempts)
            self._event(conn, run_id, "RUN_CLOSED", {"delivery_status": delivery_status, "archive_status": archive_status})

    def _queue_state_mirror(self, conn, run, key, attempts):
        payload = _run(run)
        payload["updated_at"] = _at(payload["updated_at"]).isoformat(timespec="microseconds").replace("+00:00", "Z")
        event = {"type": "run_state", "key": payload["request_id"], "version": payload["updated_at"], "payload": payload}
        self._enqueue(conn, "MIRROR", key, event, payload["run_id"], attempts)
