
CALL ops.load_file('stores',          'backfill/stores.csv',          'backfill');
CALL ops.load_file('items',           'backfill/items.csv',           'backfill');
CALL ops.load_file('holidays_events', 'backfill/holidays_events.csv', 'backfill');
CALL ops.load_file('transactions',    'backfill/transactions.csv',    'backfill');
CALL ops.load_file('oil',             'backfill/oil.csv',             'backfill');
CALL ops.load_file('train',           'backfill/train.csv',           'backfill');   -- 29M rows: a few minutes

CALL ops.load_file('stores', 'backfill/NOPE.csv', 'backfill');
SELECT COUNT(*) FROM bronze.stores;

