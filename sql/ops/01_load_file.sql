-- Load ONE file into ONE bronze table, safely, with logging.
-- Data changes: all-or-nothing. Log entry: always kept, even on failure.
CREATE OR REPLACE PROCEDURE ops.load_file(
    p_table     TEXT,   -- bronze table name, e.g. 'stores'
    p_file      TEXT,   -- path inside /data/landing, e.g. 'backfill/stores.csv'
    p_batch_id  TEXT    -- e.g. 'backfill' or '2017-07-01'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_columns   TEXT;     -- source columns, e.g. 'store_nbr, city, ...'
    v_rows      BIGINT;   -- rows inserted into bronze
    v_rows_in   BIGINT;   -- rows found in the file
    v_audit_id  BIGINT;   -- this load's row in the audit log
BEGIN
    -- 0) Open the log entry. OUTSIDE the inner block -> survives a failure.
    INSERT INTO ops.audit_log (batch_id, table_name, source_file, status)
    VALUES (p_batch_id, p_table, p_file, 'running')
    RETURNING audit_id INTO v_audit_id;

    -- Inner block = the risky work. Starts with an automatic savepoint.
    BEGIN
        -- 1) Source columns from the catalog (skip _metadata columns)
        SELECT string_agg(quote_ident(column_name), ', ' ORDER BY ordinal_position)
        INTO v_columns
        FROM information_schema.columns
        WHERE table_schema = 'bronze'
          AND table_name   = p_table
          AND column_name NOT LIKE '\_%';

        IF v_columns IS NULL THEN
            RAISE EXCEPTION 'Table bronze.% does not exist', p_table;
        END IF;

        -- 2) Remove what this batch loaded before (safe re-runs)
        EXECUTE format('DELETE FROM bronze.%I WHERE _batch_id = %L', p_table, p_batch_id);

        -- 3) Empty temp table with the same source columns
        DROP TABLE IF EXISTS tmp_load;
        EXECUTE format('CREATE TEMP TABLE tmp_load AS SELECT %s FROM bronze.%I WITH NO DATA',
                       v_columns, p_table);

        -- 4) Bulk-load the file, then count what came in
        EXECUTE format('COPY tmp_load FROM %L WITH (FORMAT csv, HEADER true)',
                       '/data/landing/' || p_file);
        SELECT COUNT(*) INTO v_rows_in FROM tmp_load;

        -- 5) Move into bronze with metadata
        EXECUTE format(
            'INSERT INTO bronze.%I (%s, _batch_id, _source_file)
             SELECT %s, %L, %L FROM tmp_load',
            p_table, v_columns, v_columns, p_batch_id, p_file);
        GET DIAGNOSTICS v_rows = ROW_COUNT;

        -- 6) Close the log entry: success
        UPDATE ops.audit_log
        SET status       = 'success',
            rows_in_file = v_rows_in,
            rows_loaded  = v_rows,
            finished_at  = clock_timestamp()
        WHERE audit_id = v_audit_id;

        RAISE NOTICE 'Loaded % rows into bronze.% (batch %)', v_rows, p_table, p_batch_id;

    EXCEPTION WHEN OTHERS THEN
        -- Everything in the inner block was undone (back to the savepoint).
        -- The 'running' log row from step 0 still exists -> mark it failed.
        UPDATE ops.audit_log
        SET status        = 'failed',
            error_message = SQLERRM,
            finished_at   = clock_timestamp()
        WHERE audit_id = v_audit_id;

        RAISE WARNING 'Load FAILED for bronze.% (batch %): %', p_table, p_batch_id, SQLERRM;
    END;
END;
$$;