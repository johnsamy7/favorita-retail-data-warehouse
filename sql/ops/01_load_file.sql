-- Load ONE file into ONE bronze table, safely:
-- delete old rows of this batch -> COPY into temp -> insert with metadata.
-- Re-runnable and all-or-nothing (a CALL is one transaction).
CREATE OR REPLACE PROCEDURE ops.load_file(
    p_table     TEXT,   -- bronze table name, e.g. 'stores'
    p_file      TEXT,   -- path inside /data/landing, e.g. 'backfill/stores.csv'
    p_batch_id  TEXT    -- e.g. 'backfill' or '2017-07-01'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_columns  TEXT;    -- source columns, e.g. 'store_nbr, city, state, type, cluster'
    v_rows     BIGINT;  -- how many rows were inserted
BEGIN
    -- 1) Read the table's source columns from the catalog (skip _metadata columns)
    SELECT string_agg(quote_ident(column_name), ', ' ORDER BY ordinal_position)
    INTO v_columns
    FROM information_schema.columns
    WHERE table_schema = 'bronze'
      AND table_name   = p_table
      AND column_name NOT LIKE '\_%';      -- \_ = a real underscore, not "any character"

    IF v_columns IS NULL THEN
        RAISE EXCEPTION 'Table bronze.% does not exist', p_table;
    END IF;

    -- 2) Remove anything this batch loaded before (safe re-runs)
    EXECUTE format('DELETE FROM bronze.%I WHERE _batch_id = %L', p_table, p_batch_id);

    -- 3) Temp table with the same source columns, but empty
    DROP TABLE IF EXISTS tmp_load;
    EXECUTE format('CREATE TEMP TABLE tmp_load AS SELECT %s FROM bronze.%I WITH NO DATA',
                   v_columns, p_table);

    -- 4) Bulk-load the file into the temp table
    EXECUTE format('COPY tmp_load FROM %L WITH (FORMAT csv, HEADER true)',
                   '/data/landing/' || p_file);

    -- 5) Move into bronze, adding metadata
    EXECUTE format(
        'INSERT INTO bronze.%I (%s, _batch_id, _source_file)
         SELECT %s, %L, %L FROM tmp_load',
        p_table, v_columns, v_columns, p_batch_id, p_file);

    GET DIAGNOSTICS v_rows = ROW_COUNT;     -- rows affected by the last command
    RAISE NOTICE 'Loaded % rows into bronze.% (batch %)', v_rows, p_table, p_batch_id;
END;
$$;

