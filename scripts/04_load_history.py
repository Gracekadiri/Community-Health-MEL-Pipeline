
import json
import os
from pathlib import Path

import psycopg2
from dotenv import load_dotenv
from psycopg2.extras import execute_values

# Read passwords and settings from the .env file
load_dotenv()

# Where the history files are
PROJECT_ROOT = Path(__file__).resolve().parent.parent
HISTORY_DIR = PROJECT_ROOT / "data" / "generated" / "history"

# The three Kobo forms, one history file each
FORMS = ["registration", "visit", "stock"]

# Insert new records; if a record already exists, update it instead (upsert)
UPSERT_SQL = """
    INSERT INTO bronze.kobo_submissions
        (form_name, instance_id, kobo_id, submitted_at, payload, load_method)
    VALUES %s
    ON CONFLICT (form_name, instance_id) DO UPDATE
    SET payload = EXCLUDED.payload,
        submitted_at = EXCLUDED.submitted_at,
        loaded_at = now()
"""


def get_connection():
    """Connect to Postgres as etl_writer, the role allowed to write to bronze only."""
    return psycopg2.connect(
        host=os.getenv("DB_HOST"),
        port=os.getenv("DB_PORT"),
        dbname=os.getenv("DB_NAME"),
        user="etl_writer",
        password=os.getenv("ETL_WRITER_PASSWORD"),
    )


def read_history(form_name):
    """Read one history file and return its records as rows for the bronze table."""
    rows = []
    with open(HISTORY_DIR / f"{form_name}.jsonl", encoding="utf-8") as f:
        for line in f:                      # each line is one complete record
            record = json.loads(line)       # text -> Python dictionary
            rows.append((
                form_name,                              # form_name
                record["meta/instanceID"],              # instance_id
                record.get("_id"),                      # kobo_id
                record["_submission_time"] + "+00:00",  # submitted_at (Kobo times are UTC)
                json.dumps(record),                     # payload: the whole record, untouched
                "bulk_history",                         # load_method
            ))
    return rows


def load_history():
    """Load all three forms in one transaction: everything commits, or nothing does."""
    with get_connection() as conn:
        with conn.cursor() as cur:
            for form_name in FORMS:
                rows = read_history(form_name)
                execute_values(cur, UPSERT_SQL, rows, page_size=1000)  # 1,000 rows per batch
                print(f"{form_name}: {len(rows)} records loaded")


if __name__ == "__main__":
    load_history()