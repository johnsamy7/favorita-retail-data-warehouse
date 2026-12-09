-- One schema per warehouse layer.
-- IF NOT EXISTS = safe to run many times (no error if it already exists).

CREATE SCHEMA IF NOT EXISTS bronze;  -- raw data, exactly as in the CSVs
CREATE SCHEMA IF NOT EXISTS silver;  -- cleaned and typed data
CREATE SCHEMA IF NOT EXISTS gold;    -- star schema for Power BI
CREATE SCHEMA IF NOT EXISTS ops;     -- logs about each data load