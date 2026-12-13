-- Load every CSV delivered for one day: data/landing/daily/YYYY-MM-DD/
-- Uses ops.load_file() for each file; reports the day's result from the audit log.
CREATE OR REPLACE PROCEDURE ops.load_day(p_day DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_batch     TEXT := to_char(p_day, 'YYYY-MM-DD');   -- '2017-07-01'
    v_folder    TEXT := 'daily/' || to_char(p_day, 'YYYY-MM-DD');
    v_file      TEXT;
    v_files     INT  := 0;      -- how many files we tried
    v_failed    INT;            -- how many of them failed
    v_first_id  BIGINT;         -- where this run starts in the log
BEGIN
    -- Remember the last log row BEFORE this run, so we only judge our own loads
    SELECT COALESCE(MAX(audit_id), 0) INTO v_first_id FROM ops.audit_log;

    -- Load every CSV in the day's folder (table name = file name without .csv)
    FOR v_file IN
        SELECT f
        FROM pg_ls_dir('/data/landing/' || v_folder) AS f
        WHERE f LIKE '%.csv'
        ORDER BY f
    LOOP
        CALL ops.load_file(
            replace(v_file, '.csv', ''),     -- 'train.csv' -> 'train'
            v_folder || '/' || v_file,       -- 'daily/2017-07-01/train.csv'
            v_batch                          -- batch id = the day
        );
        v_files := v_files + 1;
    END LOOP;

    -- Did any file in THIS run fail?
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