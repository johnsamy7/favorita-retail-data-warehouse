-- Bronze: exact copy of stores.csv + metadata about each load.
CREATE TABLE IF NOT EXISTS bronze.stores (
    store_nbr     TEXT,
    city          TEXT,
    state         TEXT,
    type          TEXT,
    cluster       TEXT,
    -- metadata (added by the pipeline)
    _batch_id     TEXT        NOT NULL,
    _source_file  TEXT        NOT NULL,
    _loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 1) Land the file in a temporary table (same columns as the CSV)
DROP TABLE IF EXISTS tmp_stores;
CREATE TEMP TABLE tmp_stores (
    store_nbr TEXT, city TEXT, state TEXT, type TEXT, cluster TEXT
);

COPY tmp_stores
FROM '/data/landing/backfill/stores.csv'
WITH (FORMAT csv, HEADER true);

-- 2) Move into bronze, adding where the rows came from
INSERT INTO bronze.stores (store_nbr, city, state, type, cluster, _batch_id, _source_file)
SELECT store_nbr, city, state, type, cluster,
       'backfill',                -- _batch_id
       'backfill/stores.csv'      -- _source_file
FROM tmp_stores;

-- ===== Load one batch: all-or-nothing, safe to re-run =====
BEGIN;

-- 1) Remove anything this batch loaded before (makes re-runs safe)
DELETE FROM bronze.stores
WHERE _batch_id = 'backfill';

-- 2) Land the file in a temporary table
DROP TABLE IF EXISTS tmp_stores;
CREATE TEMP TABLE tmp_stores (
    store_nbr TEXT, city TEXT, state TEXT, type TEXT, cluster TEXT
);

COPY tmp_stores
FROM '/data/landing/backfill/stores.csv'
WITH (FORMAT csv, HEADER true);

-- 3) Insert into bronze with metadata
INSERT INTO bronze.stores (store_nbr, city, state, type, cluster, _batch_id, _source_file)
SELECT store_nbr, city, state, type, cluster,
       'backfill', 'backfill/stores.csv'
FROM tmp_stores;

COMMIT;   -- only now do the changes become permanent

SELECT COUNT(*) FROM bronze.stores;