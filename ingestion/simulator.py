"""
Batch simulator: turns the raw Kaggle files into the batches a real
shop system would deliver (one backfill + one folder per day).
"""
from pathlib import Path

import pandas as pd

RAW_DIR = Path("data/raw")
WINDOW_START = "2016-08-16"   # first day we keep
WINDOW_END = "2017-08-15"     # last day in the dataset
CHUNK_SIZE = 1_000_000        # rows read into memory at a time


def read_train_window(start=WINDOW_START, end=WINDOW_END):
    """Read train.csv in chunks and yield only the rows inside [start, end]."""
    chunks = pd.read_csv(
        RAW_DIR / "train.csv",
        chunksize=CHUNK_SIZE,
        dtype={
            "id": "int64",
            "store_nbr": "int16",       # small ints save memory
            "item_nbr": "int32",
            "unit_sales": "float64",    # decimals: some items sold by kg
            "onpromotion": "boolean",   # True / False / missing
        },
    )
    for chunk in chunks:
        # dates are 'YYYY-MM-DD' text, so text comparison sorts correctly
        in_window = chunk[(chunk["date"] >= start) & (chunk["date"] <= end)]
        if not in_window.empty:
            yield in_window


if __name__ == "__main__":
    # quick self-check: count the rows that pass the filter
    total = 0
    for chunk in read_train_window():
        total += len(chunk)
    print(f"Rows in window: {total:,}")