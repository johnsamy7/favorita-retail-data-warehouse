
from pathlib import Path

import pandas as pd

LANDING = Path("data/landing")
HISTORY_WORDS = ["date", "valid", "from", "to", "updated", "version", "effective"]


def profile_table(name, key):
    """Checks 1-4: schema, key uniqueness, nulls, cardinality."""
    df = pd.read_csv(LANDING / "backfill" / f"{name}.csv")
    print(f"\n========== {name} ==========")

    # CHECK 1: shape & schema
    print("\n[1] rows, columns:", df.shape)
    print(df.dtypes)
    print(df.head())

    # CHECK 2: primary key uniqueness
    print(f"\n[2] duplicate {key} values:", df.duplicated(subset=[key]).sum())

    # CHECK 3: nulls per column
    print("\n[3] nulls per column:")
    print(df.isna().sum())

    # CHECK 4: cardinality (distinct values per column)
    print("\n[4] distinct values per column:")
    print(df.nunique())
    return df


def check_history_columns(df, name):
    """CHECK 5: does the table have any column that records time or version?"""
    found = [c for c in df.columns if any(w in c.lower() for w in HISTORY_WORDS)]
    print(f"\n[5] {name}: columns that look like time/version:", found)


def check_change_deliveries(name):
    """CHECK 6: do the daily batches ever deliver a new version of this table?"""
    files = sorted(LANDING.glob(f"daily/*/{name}.csv"))
    print(f"[6] {name}: new versions delivered in daily batches:", len(files))


def check_orphans(stores, items):
    """CHECK 7: referential integrity between sales (fact) and reference tables."""
    sales = pd.read_csv(
        LANDING / "backfill" / "train.csv",
        usecols=["store_nbr", "item_nbr"],   # only the 2 key columns -> low memory
    )
    sale_stores, sale_items = set(sales["store_nbr"]), set(sales["item_nbr"])
    ref_stores, ref_items = set(stores["store_nbr"]), set(items["item_nbr"])

    print("\n[7] stores in sales but NOT in stores.csv:", len(sale_stores - ref_stores))
    print("[7] items  in sales but NOT in items.csv: ", len(sale_items - ref_items))
    print("[7] stores in stores.csv with NO sales:   ", len(ref_stores - sale_stores))
    print("[7] items  in items.csv with NO sales:    ", len(ref_items - sale_items))


if __name__ == "__main__":
    stores = profile_table("stores", key="store_nbr")
    items = profile_table("items", key="item_nbr")

    print("\n========== history & change ==========")
    check_history_columns(stores, "stores")
    check_history_columns(items, "items")
    check_change_deliveries("stores")
    check_change_deliveries("items")

    print("\n========== referential integrity ==========")
    check_orphans(stores, items)