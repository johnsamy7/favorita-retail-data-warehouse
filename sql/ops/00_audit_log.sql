-- One row per load attempt: what, how many, when, result.
CREATE TABLE IF NOT EXISTS ops.audit_log (
    audit_id       BIGSERIAL   PRIMARY KEY,       -- auto-numbered 1, 2, 3...
    batch_id       TEXT        NOT NULL,
    table_name     TEXT        NOT NULL,
    source_file    TEXT        NOT NULL,
    status         TEXT        NOT NULL
                   CHECK (status IN ('running', 'success', 'failed')),
    rows_in_file   BIGINT,
    rows_loaded    BIGINT,
    error_message  TEXT,
    started_at     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    finished_at    TIMESTAMPTZ
);