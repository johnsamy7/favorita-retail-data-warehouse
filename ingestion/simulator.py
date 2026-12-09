"""
Batch simulator: turns the raw Kaggle files into the batches a real
shop system would deliver (one backfill + one folder per day).
"""
from pathlib import Path
import shutil
import pandas as pd

# ---------- settings ----------
RAW_DIR = Path("data/raw")
LANDING_DIR = Path("data/landing")
WINDOW_START = "2016-08-16"   # first day we keep
WINDOW_END = "2017-08-15"     # last day in the dataset
BACKFILL_END = "2017-05-31"   # last day of history
DAILY_START = "2017-06-01"    # first nightly batch (day after BACKFILL_END)
CHUNK_SIZE = 1_000_000        # rows read into memory at a time
REFERENCE_FILES = ["stores.csv", "items.csv", "holidays_events.csv"]
# Fake changes to show SCD2: (date, key value, column, new value)
STORE_CHANGES = [
    ("2017-07-01", 5,  "cluster", 13),
    ("2017-07-20", 10, "type",    "B"),
    ("2017-07-20", 10, "cluster", 6),
]
ITEM_CHANGES = [
    ("2017-06-15", 96995,  "class", 1016),
    ("2017-08-01", 103520, "class", 1040),
]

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


def split_event_file(file_name):
    """Split a small daily file (e.g. transactions, oil) like sales:
    history -> one backfill file, June-August -> one file per day."""
    df = pd.read_csv(RAW_DIR / file_name)   # small file, no chunks needed
    df = df[(df["date"] >= WINDOW_START) & (df["date"] <= WINDOW_END)]

    # history part -> backfill
    backfill_dir = LANDING_DIR / "backfill"
    backfill_dir.mkdir(parents=True, exist_ok=True)
    backfill = df[df["date"] <= BACKFILL_END]
    backfill.to_csv(backfill_dir / file_name, index=False)

    # nightly part -> into that day's folder
    daily = df[df["date"] >= DAILY_START]
    for day, day_rows in daily.groupby("date"):
        day_dir = LANDING_DIR / "daily" / day
        day_dir.mkdir(parents=True, exist_ok=True)
        day_rows.to_csv(day_dir / file_name, index=False)

    print(f"{file_name}: {len(backfill):,} backfill rows, "
          f"{daily['date'].nunique()} daily files")


def copy_reference_files():
    """Copy descriptive files (stores, items, holidays) into the backfill as-is."""
    backfill_dir = LANDING_DIR / "backfill"
    backfill_dir.mkdir(parents=True, exist_ok=True)

    for name in REFERENCE_FILES:
        shutil.copy(RAW_DIR / name, backfill_dir / name)   # overwrites -> safe to re-run
        print(f"Copied {name}")


def inject_reference_changes(file_name, key, changes):
    """Deliver a full, updated copy of a reference file on each change date.
    Changes add up: later files include all earlier changes."""
    current = pd.read_csv(RAW_DIR / file_name)   # always start from the original

    for day, key_value, column, new_value in sorted(changes):   # oldest first
        row = current[key] == key_value
        if not row.any():
            raise ValueError(f"{key}={key_value} not found in {file_name}")

        old_value = current.loc[row, column].iloc[0]
        current.loc[row, column] = new_value          # apply the change

        day_dir = LANDING_DIR / "daily" / day
        day_dir.mkdir(parents=True, exist_ok=True)
        current.to_csv(day_dir / file_name, index=False)   # full snapshot

        print(f"{day}: {file_name} {key}={key_value} "
              f"{column}: {old_value} -> {new_value}")


# ---------- run ----------
if __name__ == "__main__":
    inject_reference_changes("stores.csv", "store_nbr", STORE_CHANGES)
    inject_reference_changes("items.csv", "item_nbr", ITEM_CHANGES)