# Favorita Retail Data Warehouse — Project Brief

> **Read this file first.** It is the single source of truth for this project.
> Any AI coding assistant (Claude Code, Codex, Antigravity, etc.) working in this repo must follow it.
> If something here conflicts with a request, ask the owner before acting.

---

## 1. What this project is

A **pure data engineering portfolio project**: a production-style data warehouse built on the
**Corporación Favorita grocery sales dataset** (Ecuadorian grocery retailer, Kaggle).

- **Owner:** John Graice — final-year Software Engineering student (graduating July 2027), targeting a
  **junior / fresh-grad Data Engineer** role at a multinational company.
- **Purpose:** prove to recruiters and interviewers that the owner can design, build, test, operate and
  explain a real warehouse — not just write SQL.
- **Learning project first:** the owner is learning while building. Understanding every piece and how
  the pieces connect matters more than speed.

### What this project is NOT
- **No machine learning / forecasting.** This is DE only. Do not add models, notebooks for ML, or MLflow.
- **Not an analytics notebook project.** Analysis happens only through the gold layer + Power BI.
- **Not the DataCo supply chain project** (a separate repo). Nothing is shared with it.

---

## 2. Final decisions (locked)

| Area | Decision |
|---|---|
| Project identity | Pure DE warehouse: ingestion, modeling, SCD2, incremental loads, data quality, BI-ready marts |
| Dataset | Favorita grocery sales — the **last 1 year** of history: 2016-08-16 → 2017-08-15 (~37M rows of `train.csv`; the last 2 years would be 71.4M, too heavy for the laptop) |
| Warehouse | **PostgreSQL** (local, in Docker) |
| Transformations | **dbt** (dbt-postgres) |
| Infra | **Docker Compose** + **GitHub Actions CI** |
| Language focus | **SQL first.** This project showcases SQL. Python only for the batch simulator (done) and a thin runner. Loading, audit log, profiling, cleaning, modeling and tests are all SQL (Postgres COPY, stored procedures, dbt). The big Python/Spark project comes later on Databricks. |
| Loading pattern | **One historical backfill**, then **simulated daily batches** |
| Gold modeling | **Kimball star schema** with **SCD Type 2** dimensions |
| Data quality | **dbt tests + dbt model contracts + an audit log** per batch |
| Consumer | **Power BI** dashboard |
| Business story | **Sales & promotion performance** (promo lift, holiday effects, oil price context, store/region/family performance) |
| Orchestration | **Python runner + Makefile** first → **Airflow DAG** wrapping the same steps as the last build step of Phase 1 |
| Target finish (Phase 1) | **~22 December 2026** |
| Phase 2 (later) | Extend to **Databricks** with the **full dataset** (PySpark + Delta Lake, same medallion design) |
| Plan tracking | Notion (roadmap + phase checklists + daily tracker) |
| Showcase | README + architecture diagram (+ dbt docs/lineage), LinkedIn post per milestone |

---

## 3. How work must be done (rules for AI assistants)

The owner chose: **"the AI builds, I learn"** — but in **very small steps** so he understands everything.

1. **One concept per step.** A step = one small, testable thing (e.g. "load `stores.csv` into bronze",
   "add the `_batch_id` column", "write `stg_stores`"). Never build a whole layer in one go.
2. **After every step, STOP** and give:
   - **What** was built (files created/changed).
   - **Why** it is needed and **how it connects** to the previous and next pieces.
   - **How to run/verify it** (exact command + an SQL query or check the owner can run in Postgres).
   - **New terms** explained in plain language.
   - Then wait for the owner's confirmation before the next step.
3. **Never skip ahead** or silently add tools, layers or features not listed here. Propose first, then wait.
4. **Ask when ambiguous.** Don't guess on design choices; offer 2–3 options with a recommendation.
5. **Explain design trade-offs** the way an interviewer would ask about them ("why incremental?",
   "what happens if this runs twice?", "why this grain?").
6. **Keep code simple and readable.** Clear names, comments on *why*, no clever one-liners.
7. **No large refactors** without asking.
8. **Owner's machine:** Windows laptop, 16 GB RAM, Docker Desktop (WSL2). Keep memory use reasonable.
9. **Discovery first — never hand over the answer.** Do not tell the owner about data problems,
   bugs or design needs in advance. First give him the full DISCOVERY code (profiling checks, queries),
   explaining which standard check data engineers run and which common problem it usually reveals —
   but NOT the fix and NOT the result. Only after he runs it and reports what he
   found: explain it and build the fix together. Learning to find problems matters as much as fixing them.
10. **Git:** one branch per phase (`phase-0-setup`, `phase-2-bronze`, …), small commits with clear
   messages, merge to `main` via PR when the phase is done and CI is green.

---

## 4. The dataset

Source: Kaggle — *Corporación Favorita Grocery Sales Forecasting*.

| File | Grain | Columns | Role |
|---|---|---|---|
| `train.csv` | store × item × day | id, date, store_nbr, item_nbr, unit_sales, onpromotion | Main **fact** source (sales) |
| `stores.csv` | store | store_nbr, city, state, type, cluster | **dim_store** |
| `items.csv` | item | item_nbr, family, class, perishable | **dim_item** |
| `transactions.csv` | store × day | date, store_nbr, transactions | **fact_transactions** |
| `oil.csv` | day | date, dcoilwtico | Daily oil price → `dim_date` attribute / context |
| `holidays_events.csv` | event × day | date, type, locale, locale_name, description, transferred | Holiday flags in `dim_date` (national / regional / local) |
| `test.csv` | — | — | **Not used** (competition file, no sales) |

### Known data quirks (must be handled and documented)
- **Negative `unit_sales`** = returns. Keep them; flag them (`is_return`). Don't delete them.
- **Sparse sales:** zero-sales rows are not in the file (no row ≠ error).
- **`onpromotion`** is null only before mid-2014 → no nulls inside our window. Add a not-null test to prove it.
- **Oil prices missing**: 43 empty values AND whole dates missing (no weekend rows) → join oil to a full calendar first, then forward-fill; keep a flag that it was filled.
- **Holidays:** `transferred = True` means the holiday was moved; the real day off is the row with
  type `Transfer`. Also handle `Bridge`, `Additional`, `Work Day`, `Event` types and
  national vs regional vs local scope (regional = state, local = city → join to stores).
- **Known events:** 16 April 2016 earthquake (affected sales for weeks); public-sector paydays on the
  15th and last day of the month. Expose these as date attributes.
- **Transactions** may be missing for some store/days.
- **Holidays:** 38 dates have more than one event row → collapse to one row per date before joining, or sales rows get duplicated (fan-out).

### Data window (confirmed 9 Dec 2026)
- Window: **2016-08-16 → 2017-08-15** (last 1 year of `train.csv`).
- **Backfill:** 2016-08-16 → 2017-05-31.
- **Daily batches:** 2017-06-01 → 2017-08-15 (~76 daily files), replayed one day at a time.

---

## 5. Architecture

```
Favorita CSVs (raw, never edited)
   │  batch simulator (Python): cut to 2-year window,
   │  write 1 backfill set + 1 folder per day, inject SCD2 changes
   ▼
LANDING   data/landing/backfill/ , data/landing/daily/YYYY-MM-DD/
   │  Python loader: Postgres COPY, adds _batch_id, _loaded_at, _source_file
   │  idempotent: re-running the same batch never creates duplicates
   ▼
BRONZE    schema `bronze` — raw tables, same columns as files + metadata
          schema `ops`    — audit_log (batch_id, table, rows_in, rows_loaded, status, started/finished)
   │  dbt staging models
   ▼
SILVER    schema `silver` — typed, renamed, deduplicated, cleaned (oil fill, holiday rules, return flag)
          dbt snapshots (SCD2) for stores and items
   │  dbt marts (incremental)
   ▼
GOLD      schema `gold` — star schema
          fact_sales, fact_transactions, dim_date, dim_store (SCD2), dim_item (SCD2)
          + mart views/tables for the Power BI story
   ▼
Power BI (connects to Postgres gold schema)

Run:  make run DATE=2017-06-01   (ingest → dbt build → tests → audit)
Later: Airflow DAG with the same tasks + backfill over a date range
All services in Docker Compose · CI on GitHub Actions (dbt build on a small sample)
```

### Gold layer design (starting point — refine in Phase 5)
- **fact_sales** — grain: **one row per store × item × day**. Measures: unit_sales, return flag,
  onpromotion. Keys: date_key, store_sk, item_sk (SCD2 surrogate keys valid on that date).
- **fact_transactions** — grain: **one row per store × day**. Measure: transactions.
- **dim_date** — calendar attributes + holiday flags (national/regional/local), payday flag,
  earthquake-period flag, oil price.
- **dim_store** (SCD2) — city, state, type, cluster + valid_from / valid_to / is_current.
- **dim_item** (SCD2) — family, class, perishable + valid_from / valid_to / is_current.
- Large facts: **incremental** dbt models; fact_sales **partitioned by month**; indexes on keys.

### SCD2 note
Favorita's `stores.csv` and `items.csv` never change. To show SCD2 working, the batch simulator
**injects a few realistic changes** in specific daily batches (e.g. a store moves to a new cluster, an
item changes class). This is deliberate and must be **documented openly in the README**.

---

## 6. Phases and steps

Each phase is split into one-concept steps (see Section 3). Each phase ends with:
a working result, green tests, a short "what I learned" note, and (for milestones) a LinkedIn post.

| # | Phase | Deliverable | Owner learns |
|---|---|---|---|
| 0 | **Setup** | Repo structure, `docker-compose.yml` with Postgres, `.env`, Python env, pre-commit, schemas `bronze/silver/gold/ops` | Docker, Compose, env vars, git branching |
| 1 | **Profile + batch simulator** | Profiling notes for each file, confirmed window, `simulator` script producing backfill + daily folders + injected SCD2 changes | How source systems deliver data; grain of each file |
| 2 | **Bronze ingestion** | SQL loading: `COPY` + a stored procedure `ops.load_day(date)`, metadata columns, `ops.audit_log`, idempotent reruns; data profiling in SQL | Bulk loading, PL/pgSQL, idempotency, batch tracking, SQL profiling |
| 3 | **dbt + silver** | dbt project, sources, staging models, cleaning rules | dbt basics (source, ref, materializations, Jinja), cleaning in SQL |
| 4 | **SCD2** | dbt snapshots for stores and items | Slowly changing dimensions, history keeping |
| 5 | **Gold star schema** | Facts + dims, surrogate keys, incremental models, late-arriving data handling | Kimball modeling, grain, conformed dims, incremental merge |
| 6 | **Data quality** | Generic + custom tests, model contracts, source freshness, failed-batch handling, audit checks (row counts in vs out) | Production-style testing |
| 7 | **Runner + CI** | `make run DATE=...`, `make backfill`, GitHub Actions running `dbt build` on sample data | Automation, CI/CD |
| 8 | **Performance** | Indexes, monthly partitioning, `EXPLAIN ANALYZE` before/after with numbers in README | Query tuning |
| 9 | **Power BI** | Dashboard: promo lift, holiday effect, sales by family/region/store type, oil context | Serving a warehouse to the business |
| 10 | **Airflow** | DAG wrapping the runner tasks, retries, backfill of a date range, Airflow in Compose | Orchestration; Airflow vs a plain script |
| 11 | **Showcase** | README, architecture diagram, dbt docs/lineage, design decisions section, LinkedIn post | Explaining design choices |

### Phase 2 of the project (after ~22 Dec) — Databricks
Rebuild/extend on Databricks with the **full dataset**: PySpark + Delta Lake medallion layers,
same star schema. Orchestration compared two ways: **Databricks Workflows** vs **Airflow triggering
Databricks jobs**. Supports the Databricks Data Engineer Associate cert.

---

## 7. Proposed repo structure

```
favorita-warehouse/
├── PROJECT_BRIEF.md          ← this file
├── README.md                 ← public showcase (written in Phase 11)
├── Makefile
├── docker-compose.yml
├── .env.example
├── .github/workflows/ci.yml
├── data/                     ← git-ignored
│   ├── raw/                  ← original Kaggle CSVs (never modified)
│   └── landing/
│       ├── backfill/
│       └── daily/YYYY-MM-DD/
├── ingestion/
│   ├── simulator.py          ← builds backfill + daily batches
│   ├── loader.py             ← loads a batch into bronze (COPY, idempotent)
│   └── run.py                ← runner: ingest → dbt build → audit
├── sql/init/                 ← schema creation, ops.audit_log
├── dbt/
│   ├── models/staging/       ← silver
│   ├── models/marts/         ← gold
│   ├── snapshots/            ← SCD2
│   ├── tests/
│   └── macros/
├── airflow/dags/             ← Phase 10
├── powerbi/                  ← .pbix + screenshots
└── docs/
    ├── architecture.png
    ├── data_profiling.md
    ├── decisions.md          ← why each design choice was made (ADR-style)
    └── learning_log.md       ← owner's notes per phase
```

### Conventions
- Schemas: `bronze`, `silver`, `gold`, `ops`.
- dbt names: `stg_<source>` (silver), `dim_<entity>`, `fact_<process>` (gold), `snap_<entity>` (snapshots).
- Surrogate keys: `<entity>_sk`; natural keys keep source names (`store_nbr`, `item_nbr`).
- Metadata columns on every bronze table: `_batch_id`, `_loaded_at`, `_source_file`.
- Dates as `DATE`, money/prices as `NUMERIC`, no floats for measures.

---

## 8. Definition of done (Phase 1 overall)

- `docker compose up` + `make backfill` + `make run DATE=<any batch date>` work on a clean machine.
- Re-running any batch produces **no duplicates** (proven by a test).
- All dbt tests and contracts pass; CI is green on `main`.
- SCD2 history visible for the injected changes.
- Performance before/after numbers documented.
- Power BI dashboard connected to `gold`.
- Airflow DAG runs the same pipeline and can backfill a date range.
- README explains architecture, design decisions, data quirks and how to run it.

---

## 9. Open items (confirm before/while building)

- [ ] **Confirm dataset version:** this brief assumes the original *Favorita Grocery Sales Forecasting*
      files (store × **item** × day). The newer *Store Sales – Time Series* playground dataset is
      store × **product family** × day and needs a different fact grain.
- [x] Window confirmed: 1 year, 2016-08-16 → 2017-08-15; backfill to 2017-05-31, daily batches after.
- [ ] Decide which SCD2 changes to inject and on which dates (Phase 1).
- [ ] Python version + package manager (default: Python 3.11 with `uv`).
- [ ] Whether AI-assistant files (e.g. `CLAUDE.md`, `AGENTS.md`) are committed or git-ignored.
