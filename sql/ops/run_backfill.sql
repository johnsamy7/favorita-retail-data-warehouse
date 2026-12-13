
CALL ops.load_file('stores',          'backfill/stores.csv',          'backfill');
CALL ops.load_file('items',           'backfill/items.csv',           'backfill');
CALL ops.load_file('holidays_events', 'backfill/holidays_events.csv', 'backfill');
CALL ops.load_file('transactions',    'backfill/transactions.csv',    'backfill');
CALL ops.load_file('oil',             'backfill/oil.csv',             'backfill');
CALL ops.load_file('train',           'backfill/train.csv',           'backfill');   -- 29M rows: a few minutes

CALL ops.load_file('stores', 'backfill/NOPE.csv', 'backfill');
SELECT COUNT(*) FROM bronze.stores;

CALL ops.load_file('stores', 'backfill/stores.csv', 'backfill');

SELECT audit_id, batch_id, table_name, status, rows_in_file, rows_loaded,
       finished_at - started_at AS duration
FROM ops.audit_log
ORDER BY audit_id;

CALL ops.load_file('stores', 'backfill/NOPE.csv', 'backfill');

SELECT audit_id, table_name, status, source_file
FROM ops.audit_log
ORDER BY audit_id;

SELECT COUNT(*) INTO v_rows_in FROM tmp_load;

CALL ops.load_file('stores', 'backfill/NOPE.csv', 'backfill');

CALL ops.load_file('stores', 'backfill/stores.csv', 'backfill');


CALL ops.load_day('2017-07-01');

SELECT table_name, source_file, status, rows_in_file, rows_loaded
FROM ops.audit_log
WHERE batch_id = '2017-07-01'
ORDER BY audit_id;

SELECT _batch_id, COUNT(*) FROM bronze.train
WHERE _batch_id = '2017-07-01'
GROUP BY _batch_id;

CALL ops.load_day('2017-09-01');

SELECT * FROM ops.audit_log ORDER BY audit_id DESC LIMIT 3;

CALL ops.load_day('2017-09-01');     -- missing delivery
CALL ops.load_day('2017-07-02');     -- a normal day

SELECT audit_id, batch_id, table_name, status, error_message
FROM ops.audit_log
ORDER BY audit_id DESC
LIMIT 6;

\timing on
CALL ops.load_range('2017-06-01', '2017-08-15');