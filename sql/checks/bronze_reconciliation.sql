-- 1) Total sales rows: must equal backfill + daily from the simulator
SELECT COUNT(*) AS total_sales_rows FROM bronze.train;

-- 2) How many batches are in each bronze table?
SELECT 'train' AS tbl, COUNT(DISTINCT _batch_id) AS batches FROM bronze.train
UNION ALL SELECT 'transactions', COUNT(DISTINCT _batch_id) FROM bronze.transactions
UNION ALL SELECT 'oil',          COUNT(DISTINCT _batch_id) FROM bronze.oil
UNION ALL SELECT 'stores',       COUNT(DISTINCT _batch_id) FROM bronze.stores
UNION ALL SELECT 'items',        COUNT(DISTINCT _batch_id) FROM bronze.items;

-- 3) Any load where rows in the file != rows loaded?
SELECT batch_id, table_name, rows_in_file, rows_loaded
FROM ops.audit_log
WHERE rows_in_file <> rows_loaded;