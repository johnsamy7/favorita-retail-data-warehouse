-- Bronze tables: exact copies of the source files (all TEXT) + load metadata.
-- Column order MUST match the CSV header (COPY fills columns by position).

CREATE TABLE IF NOT EXISTS bronze.items (
    item_nbr      TEXT,
    family        TEXT,
    class         TEXT,
    perishable    TEXT,
    _batch_id     TEXT        NOT NULL,
    _source_file  TEXT        NOT NULL,
    _loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS bronze.holidays_events (
    date          TEXT,
    type          TEXT,
    locale        TEXT,
    locale_name   TEXT,
    description   TEXT,
    transferred   TEXT,
    _batch_id     TEXT        NOT NULL,
    _source_file  TEXT        NOT NULL,
    _loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS bronze.transactions (
    date          TEXT,
    store_nbr     TEXT,
    transactions  TEXT,
    _batch_id     TEXT        NOT NULL,
    _source_file  TEXT        NOT NULL,
    _loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS bronze.oil (
    date          TEXT,
    dcoilwtico    TEXT,
    _batch_id     TEXT        NOT NULL,
    _source_file  TEXT        NOT NULL,
    _loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS bronze.train (
    id            TEXT,
    date          TEXT,
    store_nbr     TEXT,
    item_nbr      TEXT,
    unit_sales    TEXT,
    onpromotion   TEXT,
    _batch_id     TEXT        NOT NULL,
    _source_file  TEXT        NOT NULL,
    _loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);


SELECT table_name, COUNT(*) AS column_count
FROM information_schema.columns
WHERE table_schema = 'bronze'
GROUP BY table_name
ORDER BY table_name;