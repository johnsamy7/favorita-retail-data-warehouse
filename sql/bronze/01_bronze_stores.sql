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
-- _loaded_at fills itself: DEFAULT now()

SELECT _batch_id, _source_file, _loaded_at, COUNT(*) AS rows
FROM bronze.stores
GROUP BY _batch_id, _source_file, _loaded_at;

SELECT COUNT(*) FROM bronze.stores;