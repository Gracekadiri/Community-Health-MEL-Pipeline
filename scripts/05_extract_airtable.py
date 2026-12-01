"""Full refresh of Airtable reference tables into bronze.airtable_records."""

import json
import os

import psycopg2
import requests
from dotenv import load_dotenv
from psycopg2.extras import execute_values

load_dotenv()

AIRTABLE_TOKEN = os.getenv("AIRTABLE_TOKEN")
AIRTABLE_URL = "https://api.airtable.com/v0"
MFL_BASE = os.getenv("AIRTABLE_MFL_BASE_ID")
PROGRAMME_BASE = os.getenv("AIRTABLE_PROGRAMME_BASE_ID")

TABLES = [
    ("master_facility_list", MFL_BASE, "master_facility_list"),
    ("ri_programme", PROGRAMME_BASE, "partners"),
    ("ri_programme", PROGRAMME_BASE, "staff"),
    ("ri_programme", PROGRAMME_BASE, "chw_roster"),
    ("ri_programme", PROGRAMME_BASE, "phc_targets"),
]

# last_seen_at is refreshed on every run, so rows deleted in Airtable can be detected downstream.
UPSERT_SQL = """
    INSERT INTO bronze.airtable_records
        (base_name, table_name, record_id, created_time, fields)
    VALUES %s
    ON CONFLICT (base_name, table_name, record_id) DO UPDATE
    SET fields = EXCLUDED.fields,
        created_time = EXCLUDED.created_time,
        last_seen_at = now()
"""


def get_connection():
    return psycopg2.connect(
        host=os.getenv("DB_HOST"),
        port=os.getenv("DB_PORT"),
        dbname=os.getenv("DB_NAME"),
        user="etl_writer",
        password=os.getenv("ETL_WRITER_PASSWORD"),
    )


def fetch_table(base_id, table_name):
    url = f"{AIRTABLE_URL}/{base_id}/{table_name}"
    headers = {"Authorization": f"Bearer {AIRTABLE_TOKEN}"}
    params = {"pageSize": 100}

    records = []
    while True:
        response = requests.get(url, headers=headers, params=params, timeout=60)
        response.raise_for_status()
        page = response.json()
        records.extend(page["records"])
        if "offset" not in page:
            break
        params["offset"] = page["offset"]
    return records


def to_row(base_name, table_name, record):
    return (
        base_name,
        table_name,
        record["id"],
        record.get("createdTime"),
        json.dumps(record["fields"]),
    )


def main():
    with get_connection() as conn:
        with conn.cursor() as cur:
            for base_name, base_id, table_name in TABLES:
                records = fetch_table(base_id, table_name)
                rows = [to_row(base_name, table_name, r) for r in records]
                if rows:
                    execute_values(cur, UPSERT_SQL, rows, page_size=500)
                print(f"{base_name}.{table_name}: {len(rows)} records")


if __name__ == "__main__":
    main()