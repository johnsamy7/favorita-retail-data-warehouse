"""
Batch simulator: turns the raw Kaggle files into the batches a real
shop system would deliver (one backfill + one folder per day).
"""
from pathlib import Path

import pandas as pd

# ---------- settings ----------
RAW_DIR = Path("data/raw")
LANDING_DIR = Path("data/landing")
WINDOW_START = "2016-08-16"   # first day we keep
WINDOW_END = "2017-08-15"     # last day in the dataset
BACKFILL_END = "2017-05-31"   # last day of history
DAILY_START = "2017-06-01"    # first nightly batch (day after BACKFILL_END)
CHUNK_SIZE = 1_000_000        # rows read into memory at a time


# ---------- functions ----------
def read_train_window(start=WINDOW_START, end=WINDOW_END):
    """Read train.csv in chunks and yield only the rows inside [start, end]."""
    chunks = pd.read_csv(
        RAW_DIR / "train.csv",
        chunksize=CHUNK_SIZE,
        dtype={
            "id": "int64",
            "store_nbr": "int16",
            "item_nbr": "int32",
            "unit_sales": "float64",
            "onpromotion": "boolean",
        },
    )
    for chunk in chunks:
        in_window = chunk[(chunk["date"] >= start) & (chunk["date"] <= end)]
        if not in_window.empty:
            yield in_window


def write_backfill_sales(end=BACKFILL_END):
    """Write all sales from the window start up to `end` into one backfill file."""
    out_dir = LANDING_DIR / "backfill"
    out_dir.mkdir(parents=True, exist_ok=True)
    out_file = out_dir / "train.csv"

    rows = 0
    first_chunk = True
    for chunk in read_train_window(end=end):
        chunk.to_csv(
            out_file,
            mode="w" if first_chunk else "a",
            header=first_chunk,
            index=False,
        )
        first_chunk = False
        rows += len(chunk)

    print(f"Backfill written: {rows:,} rows -> {out_file}")
    return rows


def write_daily_sales(start=DAILY_START, end=WINDOW_END):
    """Write one folder per day: data/landing/daily/YYYY-MM-DD/train.csv"""
    daily_root = LANDING_DIR / "daily"
    seen_dates = set()

    for chunk in read_train_window(start=start, end=end):
        for day, day_rows in chunk.groupby("date"):
            day_dir = daily_root / day
            day_dir.mkdir(parents=True, exist_ok=True)

            first_time = day not in seen_dates
            day_rows.to_csv(
                day_dir / "train.csv",
                mode="w" if first_time else "a",
                header=first_time,
                index=False,
            )
            seen_dates.add(day)

    print(f"Daily batches written: {len(seen_dates)} days")
    return sorted(seen_dates)


# ---------- run ----------
if __name__ == "__main__":
    write_backfill_sales()
    write_daily_sales()