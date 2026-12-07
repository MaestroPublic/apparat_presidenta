CREATE TABLE pa.evidence_observations (
    revision bigint NOT NULL REFERENCES pa.evidence_revisions,
    collection_id bigint NOT NULL REFERENCES pa.collections,
    observed_at timestamptz NOT NULL,
    PRIMARY KEY (revision, collection_id)
);
INSERT INTO pa.evidence_observations (revision, collection_id, observed_at)
    SELECT revision, collection_id, observed_at FROM pa.evidence_revisions WHERE collection_id IS NOT NULL;
REVOKE ALL ON TABLE pa.evidence_observations FROM PUBLIC;
CREATE TRIGGER pa_immutable_evidence_observation BEFORE UPDATE OR DELETE ON pa.evidence_observations
    FOR EACH ROW EXECUTE FUNCTION pa.guard_immutable_row();
