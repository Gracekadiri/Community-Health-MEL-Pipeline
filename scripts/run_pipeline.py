"""Run the nightly pipeline: extract Kobo, extract Airtable, check source freshness, then dbt build.

Each step runs in turn; if one fails, the run stops and exits with an error,
so the scheduler marks the run as failed and sends an alert.
"""

import argparse
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent

STEPS = [
    ("extract_kobo", [sys.executable, "scripts/04_extract_kobo.py"]),
    ("extract_airtable", [sys.executable, "scripts/05_extract_airtable.py"]),
    ("reconcile_sources", [sys.executable, "scripts/06_reconcile_sources.py"]),
    ("source_freshness", ["dbt", "source", "freshness"]),
    ("dbt_build", ["dbt", "build"]),
]


def log(message):
    print(f"{datetime.now(timezone.utc):%Y-%m-%d %H:%M:%S} UTC  {message}", flush=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--skip", nargs="*", default=[], help="step names to skip")
    args = parser.parse_args()

    started = time.time()
    for name, command in STEPS:
        if name in args.skip:
            log(f"{name}: skipped")
            continue
        log(f"{name}: started")
        step_start = time.time()
        result = subprocess.run(command, cwd=PROJECT_ROOT)
        if result.returncode != 0:
            log(f"{name}: FAILED after {time.time() - step_start:.0f}s")
            sys.exit(result.returncode)
        log(f"{name}: finished in {time.time() - step_start:.0f}s")
    log(f"pipeline finished in {time.time() - started:.0f}s")


if __name__ == "__main__":
    main()
