-- Load every day between p_start and p_end (inclusive), one day at a time.
-- COMMIT after each day: finished days are saved even if a later day crashes.
CREATE OR REPLACE PROCEDURE ops.load_range(p_start DATE, p_end DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_day DATE;
BEGIN
    FOR v_day IN
        SELECT generate_series(p_start, p_end, interval '1 day')::date
    LOOP
        CALL ops.load_day(v_day);
        COMMIT;   -- save this day permanently before starting the next
    END LOOP;
END;
$$;