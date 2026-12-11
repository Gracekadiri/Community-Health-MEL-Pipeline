"""
06_reconcile_sources.py

Source-to-bronze reconciliation. Runs after both extracts.

For each Kobo form and Airtable table, compares how many records the source
holds with how many landed in bronze, writes every result to
bronze.reconciliation_log, and exits with an error if any check fails, so
the nightly run stops before dbt builds on incomplete data.

What is compared:
- Kobo: the submission count Kobo reports for the form vs bronze rows for that
  form loaded through the API. Rows from the one-off history load
  (load_method = 'bulk_history') were never in Kobo, so they are left out.
- Airtable: the record count in the Airtable table vs bronze rows seen in the
  latest extract. The extract upserts every row in one transaction, so all rows
  touched by one run share the same last_seen_at.
"""

import os
import sys
from datetime import datetime, timezone

import psycopg2
import requests
from dotenv import load_dotenv

load_dotenv()

KOBO_SERVER = os.getenv("KOBO_SERVER").rstrip("/")
KOBO_TOKEN = os.getenv("KOBO_TOKEN")
KOBO_FORMS = {
    "registration": os.getenv("KOBO_REGISTRATION_UID"),
    "visit": os.getenv("KOBO_VISIT_UID"),
    "stock": os.getenv("KOBO_STOCK_UID"),
}

AIRTABLE_TOKEN = os.getenv("AIRTABLE_TOKEN")
AIRTABLE_URL = "https://api.airtable.com/v0"
MFL_BASE = os.getenv("AIRTABLE_MFL_BASE_ID")
PROGRAMME_BASE = os.getenv("AIRTABLE_PROGRAMME_BASE_ID")
AIRTABLE_TABLES = [
    ("master_facility_list", MFL_BASE, "master_facility_list"),
    ("ri_programme", PROGRAMME_BASE, "partners"),
    ("ri_programme", PROGRAMME_BASE, "staff"),
    ("ri_programme", PROGRAMME_BASE, "chw_roster"),
    ("ri_programme", PROGRAMME_BASE, "phc_targets"),
]

CREATE_LOG_SQL = """
    CREATE TABLE IF NOT EXISTS bronze.reconciliation_log (
        run_at        timestamptz NOT NULL,
        check_name    text        NOT NULL,
        source_count  integer     NOT NULL,
        bronze_count  integer     NOT NULL,
        passed        boolean     NOT NULL,
        PRIMARY KEY (run_at, check_name)
    )
"""

INSERT_LOG_SQL = """
    INSERT INTO bronze.reconciliation_log (run_at, check_name, source_count, bronze_count, passed)
    VALUES (%s, %s, %s, %s, %s)
"""


def get_connection():
    """Connect as etl_writer, the role that owns bronze."""
    return psycopg2.connect(
        host=os.getenv("DB_HOST"),
        port=os.getenv("DB_PORT"),
        dbname=os.getenv("DB_NAME"),
        user="etl_writer",
        password=os.getenv("ETL_WRITER_PASSWORD"),
    )


def count_in_kobo(asset_uid):
    """Ask Kobo how many submissions the form holds. One record is enough: the reply carries the total."""
    url = f"{KOBO_SERVER}/api/v2/assets/{asset_uid}/data/"
    headers = {"Authorization": f"Token {KOBO_TOKEN}"}
    response = requests.get(url, headers=headers, params={"format": "json", "limit": 1}, timeout=60)
    response.raise_for_status()
    return response.json()["count"]


def count_kobo_in_bronze(cur, form_name):
    """Count bronze rows for the form that came through the API."""
    cur.execute(
        """
        SELECT count(*)
        FROM bronze.kobo_submissions
        WHERE form_name = %s AND load_method = 'api'
        """,
        (form_name,),
    )
    return cur.fetchone()[0]


def count_in_airtable(base_id, table_name):
    """Count records in an Airtable table, page by page (Airtable has no count endpoint)."""
    url = f"{AIRTABLE_URL}/{base_id}/{table_name}"
    headers = {"Authorization": f"Bearer {AIRTABLE_TOKEN}"}
    params = {"pageSize": 100}
    total = 0
    while True:
        response = requests.get(url, headers=headers, params=params, timeout=60)
        response.raise_for_status()
        page = response.json()
        total += len(page["records"])
        if "offset" not in page:
            return total
        params["offset"] = page["offset"]


def count_airtable_in_bronze(cur, base_name, table_name):
    """Count bronze rows touched by the latest Airtable extract of this table."""
    cur.execute(
        """
        SELECT count(*)
        FROM bronze.airtable_records
        WHERE base_name = %s
          AND table_name = %s
          AND last_seen_at = (
              SELECT max(last_seen_at)
              FROM bronze.airtable_records
              WHERE base_name = %s AND table_name = %s
          )
        """,
        (base_name, table_name, base_name, table_name),
    )
    return cur.fetchone()[0]


def main():
    run_at = datetime.now(timezone.utc)
    results = []

    with get_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(CREATE_LOG_SQL)

            for form_name, asset_uid in KOBO_FORMS.items():
                source_count = count_in_kobo(asset_uid)
                bronze_count = count_kobo_in_bronze(cur, form_name)
                results.append((f"kobo_{form_name}", source_count, bronze_count))

            for base_name, base_id, table_name in AIRTABLE_TABLES:
                source_count = count_in_airtable(base_id, table_name)
                bronze_count = count_airtable_in_bronze(cur, base_name, table_name)
                results.append((f"airtable_{table_name}", source_count, bronze_count))

            for check_name, source_count, bronze_count in results:
                passed = source_count == bronze_count
                cur.execute(INSERT_LOG_SQL, (run_at, check_name, source_count, bronze_count, passed))

    failed = []
    for check_name, source_count, bronze_count in results:
        status = "ok" if source_count == bronze_count else "MISMATCH"
        print(f"{check_name:<28} source {source_count:>7}   bronze {bronze_count:>7}   {status}")
        if source_count != bronze_count:
            failed.append(check_name)

    if failed:
        print(f"Reconciliation failed: {', '.join(failed)}")
        sys.exit(1)
    print("Reconciliation passed: every source count matches bronze.")


if __name__ == "__main__":
    main()
