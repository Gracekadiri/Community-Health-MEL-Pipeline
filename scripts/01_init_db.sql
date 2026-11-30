-- 01_init_db.sql
-- Creates the medallion layers for the Community Health MEL Pipeline.

CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS gold;

GRANT USAGE, CREATE ON SCHEMA bronze TO etl_writer;

GRANT USAGE ON SCHEMA bronze TO dbt_transformer;
GRANT USAGE, CREATE ON SCHEMA silver TO dbt_transformer;
GRANT USAGE, CREATE ON SCHEMA gold TO dbt_transformer;

GRANT USAGE ON SCHEMA gold TO mel_analyst;

-- Roles: one per job, each with only the access it needs.
CREATE ROLE etl_writer LOGIN;
CREATE ROLE dbt_transformer LOGIN;
CREATE ROLE mel_analyst LOGIN;

CREATE EXTENSION IF NOT EXISTS fuzzystrmatch SCHEMA public;