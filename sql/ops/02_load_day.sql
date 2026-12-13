-- Load every CSV delivered for one day: data/landing/daily/YYYY-MM-DD/
-- Missing or empty deliveries are logged as 'failed' instead of crashing.
CREATE OR REPLACE PROCEDURE ops.load_day(p_day DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_batch     TEXT := to_char(p_day, 'YYYY-MM-DD');
    v_folder    TEXT := 'daily/' || to_char(p_day, 'YYYY-MM-DD');
    v_file      TEXT;
    v_files     INT  := 0;
    v_failed    INT;
    v_first_id  BIGINT;
BEGIN
    -- 0) Is the delivery there at all? (true = return NULL instead of an error)
    IF pg_stat_file('/data/landing/' || v_folder, true) IS NULL THEN
        INSERT INTO ops.audit_log
            (batch_id, table_name, source_file, status, error_message, finished_at)
        VALUES
            (v_batch, '(all)', v_folder, 'failed',
             'Delivery missing: folder not found', clock_timestamp());
        RAISE WARNING 'Day %: delivery MISSING (no folder %)', v_batch, v_folder;
        RETURN;   -- stop here, nothing to load
    END IF;

    -- Remember the last log row BEFORE this run
    SELECT COALESCE(MAX(audit_id), 0) INTO v_first_id FROM ops.audit_log;

    -- 1) Load every CSV in the folder (table name = file name without .csv)
    FOR v_file IN
        SELECT f
        FROM pg_ls_dir('/data/landing/' || v_folder) AS f
        WHERE f LIKE '%.csv'
        ORDER BY f
    LOOP
        CALL ops.load_file(
            replace(v_file, '.csv', ''),
            v_folder || '/' || v_file,
            v_batch
        );
        v_files := v_files + 1;
    END LOOP;

    -- 2) Folder existed but had no CSV files -> also a failed delivery
    IF v_files = 0 THEN
        INSERT INTO ops.audit_log
            (batch_id, table_name, source_file, status, error_message, finished_at)
        VALUES
            (v_batch, '(all)', v_folder, 'failed',
             'Delivery empty: no CSV files in folder', clock_timestamp());
        RAISE WARNING 'Day %: delivery EMPTY', v_batch;
        RETURN;
    END IF;

    -- 3) Did any file in THIS run fail?
    SELECT COUNT(*) INTO v_failed
    FROM ops.audit_log
    WHERE audit_id > v_first_id
      AND status = 'failed';

    IF v_failed > 0 THEN
        RAISE WARNING 'Day %: % of % files FAILED - check ops.audit_log', v_batch, v_failed, v_files;
    ELSE
        RAISE NOTICE 'Day %: all % files loaded', v_batch, v_files;
    END IF;
END;
$$;