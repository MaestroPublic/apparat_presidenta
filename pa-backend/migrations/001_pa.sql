CREATE SCHEMA pa;
REVOKE ALL ON SCHEMA pa FROM PUBLIC;

CREATE TABLE pa.requests (
    request_id uuid PRIMARY KEY,
    requested_at timestamptz NOT NULL,
    requested_by text NOT NULL CHECK (requested_by <> ''),
    environment text NOT NULL CHECK (environment <> ''),
    run_id uuid,
    rejected boolean NOT NULL DEFAULT false,
    updated_at timestamptz NOT NULL DEFAULT clock_timestamp()
);

CREATE TABLE pa.runs (
    run_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    request_id uuid NOT NULL UNIQUE REFERENCES pa.requests,
    cutoff timestamptz NOT NULL,
    window_start timestamptz,
    config jsonb NOT NULL CHECK (jsonb_typeof(config) = 'object'),
    phase text NOT NULL DEFAULT 'REPORTS' CHECK (phase IN (
        'REPORTS','SYNTHESIS','DIRECTED','RISK','RISER','TECHNICAL','FINALIZING','PUBLISHING','CLOSED'
    )),
    outcome text CHECK (outcome IN (
        'RESEARCH_FAILED','INSUFFICIENT_REPORTS','NO_ACTIONABLE_SIGNAL','SIGNALS_SELECTED','RESEARCH_ONLY'
    )),
    archive_status text NOT NULL DEFAULT 'PENDING' CHECK (archive_status IN ('PENDING','SAVED','FAILED')),
    delivery_status text NOT NULL DEFAULT 'PENDING' CHECK (delivery_status IN ('PENDING','SENT','SKIPPED','FAILED','UNCERTAIN')),
    started_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    updated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    finalized_at timestamptz,
    closed_at timestamptz,
    CHECK ((phase = 'CLOSED') = (closed_at IS NOT NULL)),
    CHECK ((outcome IS NOT NULL) = (finalized_at IS NOT NULL)),
    CHECK ((phase IN ('PUBLISHING','CLOSED')) = (finalized_at IS NOT NULL))
);
ALTER TABLE pa.requests ADD FOREIGN KEY (run_id) REFERENCES pa.runs;
CREATE UNIQUE INDEX pa_single_active_run ON pa.runs ((true)) WHERE closed_at IS NULL;
CREATE INDEX pa_run_cutoff ON pa.runs (cutoff DESC);

CREATE TABLE pa.watermark (
    singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
    cutoff timestamptz NOT NULL
);

CREATE TABLE pa.configurations (
    environment text PRIMARY KEY,
    config jsonb NOT NULL CHECK (jsonb_typeof(config) = 'object'),
    updated_at timestamptz NOT NULL DEFAULT clock_timestamp()
);

CREATE TABLE pa.collections (
    collection_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    key text NOT NULL UNIQUE,
    source_key text NOT NULL,
    domain text CHECK (domain IN ('fed','public','timely','insider')),
    is_directed boolean NOT NULL DEFAULT false,
    observed_at timestamptz NOT NULL,
    response jsonb,
    error text,
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX pa_collection_coverage ON pa.collections (domain, source_key, observed_at DESC);

CREATE TABLE pa.evidence_items (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_key text NOT NULL,
    external_id text NOT NULL,
    domain text NOT NULL,
    UNIQUE (source_key, external_id)
);

CREATE TABLE pa.evidence_revisions (
    revision bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    item_id bigint NOT NULL REFERENCES pa.evidence_items,
    collection_id bigint REFERENCES pa.collections,
    observed_at timestamptz NOT NULL,
    payload jsonb NOT NULL CHECK (jsonb_typeof(payload) = 'object'),
    content_hash text NOT NULL CHECK (length(content_hash) = 64),
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (item_id, revision)
);
CREATE INDEX pa_evidence_revisions_item ON pa.evidence_revisions (item_id, revision DESC);

CREATE TABLE pa.enrichments (
    analysis_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    revision bigint NOT NULL REFERENCES pa.evidence_revisions,
    analysis jsonb NOT NULL CHECK (jsonb_typeof(analysis) = 'object'),
    analysis_hash text NOT NULL CHECK (length(analysis_hash) = 64),
    analyzed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (revision, analysis_id)
);
CREATE INDEX pa_enrichments_revision ON pa.enrichments (revision, analysis_id DESC);

-- The service writes this marker after the analysis has committed. The marker's
-- clock time proves the analysis already existed durably on that clock.
CREATE TABLE pa.enrichment_publications (
    analysis_id bigint PRIMARY KEY REFERENCES pa.enrichments,
    published_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX pa_enrichment_publications_cutoff ON pa.enrichment_publications (published_at, analysis_id);

CREATE TABLE pa.candidates (
    run_id uuid NOT NULL REFERENCES pa.runs,
    key text NOT NULL,
    research jsonb NOT NULL CHECK (jsonb_typeof(research) = 'object'),
    riser_score smallint CHECK (riser_score BETWEEN 0 AND 100),
    risk_closed_at timestamptz,
    PRIMARY KEY (run_id, key)
);

CREATE TABLE pa.directed_research (
    run_id uuid NOT NULL REFERENCES pa.runs,
    key text NOT NULL,
    candidate_key text NOT NULL,
    parent_key text,
    request jsonb NOT NULL CHECK (jsonb_typeof(request) = 'object'),
    result jsonb,
    review jsonb,
    PRIMARY KEY (run_id, key),
    FOREIGN KEY (run_id, candidate_key) REFERENCES pa.candidates (run_id, key),
    UNIQUE (run_id, key, candidate_key),
    FOREIGN KEY (run_id, parent_key, candidate_key) REFERENCES pa.directed_research (run_id, key, candidate_key),
    CHECK (parent_key IS DISTINCT FROM key)
);

CREATE TABLE pa.run_evidence (
    membership_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id uuid NOT NULL REFERENCES pa.runs,
    item_id bigint NOT NULL,
    revision bigint NOT NULL,
    analysis_id bigint,
    tag text NOT NULL CHECK (tag IN ('NEW','BACKLOG','HISTORICAL','DEC','REPLAY')),
    dec_key text,
    FOREIGN KEY (item_id, revision) REFERENCES pa.evidence_revisions (item_id, revision),
    FOREIGN KEY (revision, analysis_id) REFERENCES pa.enrichments (revision, analysis_id),
    FOREIGN KEY (run_id, dec_key) REFERENCES pa.directed_research (run_id, key),
    UNIQUE NULLS NOT DISTINCT (run_id, revision, dec_key),
    CHECK ((tag = 'DEC') = (dec_key IS NOT NULL)),
    CHECK (tag = 'DEC' OR analysis_id IS NOT NULL)
);
CREATE INDEX pa_run_evidence_analysis ON pa.run_evidence (analysis_id, run_id);

CREATE TABLE pa.evidence_consumptions (
    analysis_id bigint PRIMARY KEY REFERENCES pa.enrichments,
    run_id uuid NOT NULL REFERENCES pa.runs,
    consumed_at timestamptz NOT NULL DEFAULT clock_timestamp()
);

CREATE TABLE pa.scores (
    run_id uuid NOT NULL,
    candidate_key text NOT NULL,
    agent text NOT NULL CHECK (agent IN ('fed','public','timely','insider')),
    status text NOT NULL CHECK (status IN ('PENDING','SCORED','UNAVAILABLE','FAILED','NOT_ELIGIBLE')),
    score smallint CHECK (score BETWEEN 0 AND 100),
    rationale text,
    attempt integer NOT NULL DEFAULT 1 CHECK (attempt > 0),
    updated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (run_id, candidate_key, agent),
    FOREIGN KEY (run_id, candidate_key) REFERENCES pa.candidates (run_id, key),
    CHECK ((status = 'SCORED') = (score IS NOT NULL)),
    CHECK (status = 'PENDING' OR coalesce(length(btrim(rationale)), 0) > 0)
);

CREATE TABLE pa.jobs (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id uuid REFERENCES pa.runs,
    kind text NOT NULL CHECK (kind <> ''),
    key text NOT NULL UNIQUE CHECK (key <> ''),
    input jsonb NOT NULL CHECK (jsonb_typeof(input) = 'object'),
    result jsonb,
    error text,
    status text NOT NULL DEFAULT 'READY' CHECK (status IN ('READY','LEASED','DONE','FAILED')),
    available_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    attempts integer NOT NULL DEFAULT 0,
    max_attempts integer NOT NULL CHECK (max_attempts > 0),
    lease_token uuid,
    lease_until timestamptz,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    finished_at timestamptz,
    CHECK (attempts BETWEEN 0 AND max_attempts),
    CHECK ((status = 'LEASED') = (lease_token IS NOT NULL)),
    CHECK ((status = 'LEASED') = (lease_until IS NOT NULL)),
    CHECK ((status IN ('DONE','FAILED')) = (finished_at IS NOT NULL))
);
CREATE INDEX pa_jobs_ready ON pa.jobs (kind, available_at, id) WHERE status = 'READY';
CREATE INDEX pa_jobs_leased ON pa.jobs (lease_until) WHERE status = 'LEASED';
CREATE INDEX pa_jobs_run ON pa.jobs (run_id, id);

CREATE TABLE pa.artifacts (
    run_id uuid PRIMARY KEY REFERENCES pa.runs,
    summary jsonb NOT NULL CHECK (jsonb_typeof(summary) = 'object'),
    markdown text NOT NULL,
    sha256 text NOT NULL CHECK (length(sha256) = 64),
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);

CREATE TABLE pa.events (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id uuid REFERENCES pa.runs,
    kind text NOT NULL,
    payload jsonb NOT NULL,
    created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX pa_events_run ON pa.events (run_id, id);

CREATE FUNCTION pa.guard_immutable_row() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    RAISE EXCEPTION '% rows are immutable', TG_TABLE_NAME USING ERRCODE = '23514';
END
$$;
CREATE TRIGGER pa_immutable_evidence BEFORE UPDATE OR DELETE ON pa.evidence_revisions
    FOR EACH ROW EXECUTE FUNCTION pa.guard_immutable_row();
CREATE TRIGGER pa_immutable_enrichment BEFORE UPDATE OR DELETE ON pa.enrichments
    FOR EACH ROW EXECUTE FUNCTION pa.guard_immutable_row();
CREATE TRIGGER pa_immutable_enrichment_publication BEFORE UPDATE OR DELETE ON pa.enrichment_publications
    FOR EACH ROW EXECUTE FUNCTION pa.guard_immutable_row();
CREATE TRIGGER pa_immutable_artifact BEFORE UPDATE OR DELETE ON pa.artifacts
    FOR EACH ROW EXECUTE FUNCTION pa.guard_immutable_row();
CREATE TRIGGER pa_immutable_event BEFORE UPDATE OR DELETE ON pa.events
    FOR EACH ROW EXECUTE FUNCTION pa.guard_immutable_row();

CREATE FUNCTION pa.guard_job() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF OLD.status IN ('DONE','FAILED') THEN
        RAISE EXCEPTION 'terminal job is immutable' USING ERRCODE = '23514';
    END IF;
    IF (NEW.key, NEW.kind, NEW.input, NEW.run_id, NEW.max_attempts) IS DISTINCT FROM
       (OLD.key, OLD.kind, OLD.input, OLD.run_id, OLD.max_attempts) THEN
        RAISE EXCEPTION 'job identity is immutable' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END
$$;
CREATE TRIGGER pa_immutable_job BEFORE UPDATE ON pa.jobs
    FOR EACH ROW EXECUTE FUNCTION pa.guard_job();

CREATE FUNCTION pa.guard_candidate() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF OLD.riser_score IS NOT NULL AND NEW.riser_score IS DISTINCT FROM OLD.riser_score THEN
        RAISE EXCEPTION 'riser score is immutable' USING ERRCODE = '23514';
    END IF;
    IF OLD.risk_closed_at IS NOT NULL AND NEW.risk_closed_at IS DISTINCT FROM OLD.risk_closed_at THEN
        RAISE EXCEPTION 'risk score collection is closed' USING ERRCODE = '23514';
    END IF;
    IF NEW.riser_score IS NOT NULL AND NEW.risk_closed_at IS NULL THEN
        RAISE EXCEPTION 'risk collection must close before accepting a riser score' USING ERRCODE = '23514';
    END IF;
    IF NEW.risk_closed_at IS NOT NULL AND OLD.risk_closed_at IS NULL AND (
        (SELECT count(*) FROM pa.scores WHERE run_id = OLD.run_id AND candidate_key = OLD.key) <> 4
        OR EXISTS (SELECT 1 FROM pa.scores WHERE run_id = OLD.run_id AND candidate_key = OLD.key AND status = 'PENDING')
    ) THEN
        RAISE EXCEPTION 'each risk outcome must be recorded before risk collection closes' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END
$$;
CREATE TRIGGER pa_candidate_score_guard BEFORE UPDATE ON pa.candidates
    FOR EACH ROW EXECUTE FUNCTION pa.guard_candidate();

CREATE FUNCTION pa.guard_score() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE
    risk_closed timestamptz;
BEGIN
    SELECT risk_closed_at INTO risk_closed FROM pa.candidates
        WHERE run_id = NEW.run_id AND key = NEW.candidate_key FOR UPDATE;
    IF risk_closed IS NOT NULL THEN
        RAISE EXCEPTION 'risk score collection is closed' USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'UPDATE' THEN
        IF (NEW.run_id, NEW.candidate_key, NEW.agent) IS DISTINCT FROM (OLD.run_id, OLD.candidate_key, OLD.agent) THEN
            RAISE EXCEPTION 'risk score identity is immutable' USING ERRCODE = '23514';
        END IF;
        IF NOT (
            (OLD.status = 'PENDING' AND NEW.status IN ('SCORED','UNAVAILABLE','FAILED') AND NEW.attempt = OLD.attempt)
            OR (OLD.status = 'UNAVAILABLE' AND NEW.status = 'PENDING' AND NEW.attempt = OLD.attempt + 1)
        ) THEN
            RAISE EXCEPTION 'invalid change to risk score outcome' USING ERRCODE = '23514';
        END IF;
    ELSIF NEW.status NOT IN ('PENDING','NOT_ELIGIBLE') OR NEW.attempt <> 1 THEN
        RAISE EXCEPTION 'invalid initial risk score outcome' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END
$$;
CREATE TRIGGER pa_score_guard BEFORE INSERT OR UPDATE ON pa.scores
    FOR EACH ROW EXECUTE FUNCTION pa.guard_score();

REVOKE ALL ON ALL TABLES IN SCHEMA pa FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA pa FROM PUBLIC;
