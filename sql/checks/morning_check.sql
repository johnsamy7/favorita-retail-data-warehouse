-- Latest attempt for every (batch, table), keep only the ones NOT successful
SELECT *
FROM (
    SELECT DISTINCT ON (batch_id, table_name)
           batch_id, table_name, status, rows_loaded, error_message, started_at
    FROM ops.audit_log
    ORDER BY batch_id, table_name, audit_id DESC   -- newest attempt first in each group
) AS latest
WHERE status <> 'success'
ORDER BY batch_id, table_name;