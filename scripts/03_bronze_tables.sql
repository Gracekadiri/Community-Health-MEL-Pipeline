-- 03_bronze_tables.sql
-- Raw landing tables. Run as etl_writer.

CREATE TABLE IF NOT EXISTS bronze.kobo_submissions (
    form_name     text        NOT NULL,
    instance_id   text        NOT NULL,
    kobo_id       bigint,
    submitted_at  timestamptz NOT NULL,
    payload       jsonb       NOT NULL,
    load_method   text        NOT NULL,
    loaded_at     timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (form_name, instance_id)
);

CREATE TABLE IF NOT EXISTS bronze.airtable_records (
    base_name        text        NOT NULL,
    table_name       text        NOT NULL,
    record_id        text        NOT NULL,
    created_time     timestamptz,
    fields           jsonb       NOT NULL,
    first_loaded_at  timestamptz NOT NULL DEFAULT now(),
    last_seen_at     timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (base_name, table_name, record_id)
);

CREATE TABLE IF NOT EXISTS bronze.load_watermarks (
    source      text        PRIMARY KEY,
    last_value  timestamptz NOT NULL,
    updated_at  timestamptz NOT NULL DEFAULT now()
);