# Community Health MEL Pipeline

An end-to-end data pipeline for a year-round routine immunisation programme across 9 LGAs in Katsina, Jigawa and Zamfara. Every night it collects community health worker (CHW) submissions from KoboToolbox and reference data from Airtable, tracks every child's vaccination schedule, and turns the gaps into a dashboard and a weekly email that tell programme teams where to act. The programme targets 90% coverage and a dropout rate below 10%.

**All data is synthetic.** No real children, caregivers, health workers or facilities are included.

**Live dashboard:** [Power BI report](https://app.powerbi.com/view?r=eyJrIjoiMmViZDRlNDAtMDAyMi00MjhjLTllOWEtNjI4NjdiOGRhNGRiIiwidCI6IjE0MGFiMzg5LWIxNGItNDE1My1iOWFiLTNiMzMzYjdhNzhiMyJ9) · **Data model docs:** [dbt docs](https://gracekadiri.github.io/Community-Health-MEL-Pipeline/)

---

## What it does

- **Extracts** new Kobo submissions every night (incremental, using a watermark) and refreshes five Airtable reference tables.
- **Transforms** raw records into a clean model with dbt: deduplicates registrations, matches mistyped child IDs, builds each child's vaccination schedule, and flags children who are overdue or have dropped out.
- **Checks itself** at every layer: source vs bronze, bronze vs silver, silver vs gold. The run stops if any count doesn't match.
- **Reports** through a two-page Power BI dashboard (this week's work, year-to-date coverage) refreshed every morning.
- **Sends a weekly digest** every Monday with Power Automate: last week against target, where children are waiting longest, and rule-based recommended actions.

## Architecture

```mermaid
flowchart LR
    K[KoboToolbox<br/>3 forms] --> E[Python extract<br/>incremental upserts]
    A[Airtable<br/>5 reference tables] --> E
    E --> R{Reconcile<br/>source vs bronze}
    R --> B[(Bronze<br/>raw JSON)]
    B --> S[(Silver<br/>dbt staging and intermediate)]
    S --> G[(Gold<br/>dbt marts)]
    G --> P[Power BI<br/>dashboard]
    P --> M[Power Automate<br/>Monday digest]
    GH[GitHub Actions<br/>nightly, in Docker] -.runs.-> E
    GH -.runs.-> S
```

## Stack

| Layer | Tool |
|---|---|
| Data collection | KoboToolbox (registration, visit and stock forms), Airtable (facility list, partners, staff, CHW roster, targets) |
| Ingestion | Python: incremental Kobo extract with a watermark, full Airtable refresh, upserts into bronze |
| Warehouse | PostgreSQL on Neon (cloud); PostgreSQL in Docker for local work |
| Transformation and tests | dbt: staging and intermediate models in silver, star schema in gold, 48 tests |
| Orchestration | GitHub Actions, nightly, running the pipeline in a Docker container |
| CI | GitHub Actions builds every model and runs every test on an empty warehouse for each push, and publishes the dbt docs |
| Reporting | Power BI (DAX, Deneb map), Power Automate (weekly email) |

## Data model

| Layer | Schema | What's in it |
|---|---|---|
| Bronze | `bronze` | Every record exactly as received (JSON), plus load watermarks and the reconciliation log |
| Silver | `silver` | Typed, cleaned staging views; intermediate tables for children, visits, doses, schedules and stock |
| Gold | `gold` | Dimensions (`dim_child`, `dim_facility`, `dim_chw`, `dim_date`), facts (`fct_child_schedule`, `fct_doses`, `fct_visits`, `fct_stock_weekly`, `fct_flags`) and `mart_facility_monthly`, laid out like the monthly DHIS2 (NHMIS) report |

Full column descriptions are in the [dbt docs](https://gracekadiri.github.io/Community-Health-MEL-Pipeline/).

## Data quality

| Check | Where | Catches |
|---|---|---|
| Source vs bronze | `scripts/06_reconcile_sources.py` | Failed or partial extracts. Results are saved in `bronze.reconciliation_log` |
| Bronze vs silver | `tests/assert_bronze_rows_reach_staging.sql` | Submissions dropped before staging |
| Silver vs gold | `tests/assert_doses_reconcile_to_gold.sql` | Doses lost or doubled by joins on the way to the dashboard |
| Personal data | `tests/assert_no_personal_data_in_gold.sql` | Names or phone numbers reaching gold |
| One dose per child and milestone | `tests/assert_one_dose_per_child_milestone.sql` | Double-counted doses |
| Stock arithmetic | `tests/assert_stock_reconciles.sql` | Stock reports that don't add up |
| Freshness | `dbt source freshness` | Stale Kobo data: warns after 2 days, fails after 4 |

Plus `unique`, `not_null`, `accepted_values` and `relationships` tests on the models.

## Privacy and access

- Caregiver phone numbers are hashed with a secret key (SHA-256) in staging. Names stay in silver only, where they help match mistyped child IDs; gold holds no names or phone numbers, and a test enforces it.
- Three database roles: `etl_writer` writes to bronze only, `dbt_transformer` builds silver and gold, `mel_analyst` reads gold only.
- Secrets live in `.env` locally and in GitHub Secrets for the nightly run. Neither is committed.
- The weekly email links to the dashboard instead of attaching child-level lists.

## Dashboard

**Week View** shows how this week is going: doses given against the weekly target by vaccine, zero-dose children reached, children waiting for a dose and defaulters, plus the stockouts and inactive CHWs behind the gaps. A table by state and LGA drills through to the list of children to visit.

**Coverage** shows year-to-date Penta1, Penta3, Measles 1 and Measles 2 coverage against the 90% target, a map of zero-dose children by state, the same by LGA, and the monthly trend.

<img width="814" height="437" alt="image" src="https://github.com/user-attachments/assets/3c80dd69-2a27-4570-88e0-7ae84ea29422" />
 <img width="851" height="437" alt="image" src="https://github.com/user-attachments/assets/47cc4d71-7052-4c4c-82ce-9b9776715e6b" />



## Key definitions

| Term | Definition |
|---|---|
| Eligible child | An active child aged 6 weeks (42 days) or older, so old enough for the first Penta dose |
| Zero-dose child | An eligible child who has not received Penta1 |
| Zero-dose rate | Zero-dose children ÷ eligible children |
| Coverage (year to date) | Doses given from 1 January to yesterday ÷ target infants for the same period, with the current month's target counted only for the days passed |
| Retention gap | (Penta1 − Penta3) ÷ Penta1: the share of children who start the Penta series but don't finish it |
| Weekly dose target | 90% of the doses falling due that week |
| Children waiting | Children overdue for a dose (overdue 4–8 weeks plus defaulters) |
| Defaulter | A child 8 or more weeks late for a dose |

## How this fits with DHIS2

Nigeria's official immunisation reporting runs through DHIS2. This pipeline is the kind of monitoring system a supporting partner runs alongside it: it follows individual children so teams know whom to visit this week, while `mart_facility_monthly` produces the same monthly totals in the NHMIS layout.

## Repository structure

```
.github/workflows/   ci.yml (tests and dbt docs on every push), nightly.yml (the nightly run)
config/              secrets.example.env, the list of settings the pipeline needs
data/reference/      Airtable reference tables used to generate the field data
dbt_transforms/      dbt project: models, tests, seeds, snapshots and macros
docs/                project brief
kobo/                the three KoboToolbox form definitions (XLSForm)
powerbi/             report (.pbix), theme and map boundaries
scripts/             database setup, extracts, reconciliation and the pipeline runner
tools/               generator for the synthetic field data
Dockerfile           the image the nightly run uses
docker-compose.yml   local PostgreSQL for development
```

## Running it yourself

1. Copy `config/secrets.example.env` to `.env` and fill in your Kobo, Airtable and database settings.
2. Start a local database with `docker compose up -d`, or create a free Neon project.
3. Create the schemas, roles and bronze tables: run `scripts/01_init_db.sql`, then `scripts/02_bronze_tables.sql` as `etl_writer`.
4. Deploy the three forms in `kobo/` to KoboToolbox and load the Airtable reference tables.
5. Generate the synthetic history with `python tools/generate_field_data.py --mode history`, then load it with `python scripts/03_load_history.py`.
6. Run the pipeline with `python scripts/run_pipeline.py`. It extracts, reconciles and runs `dbt build`.
7. Open `powerbi/Community Health MEL Dashboard.pbix` and point it at your database.

For the nightly run, add the same settings as GitHub Secrets. The workflow in `.github/workflows/nightly.yml` submits the day's synthetic records to Kobo, then runs the pipeline in Docker.
