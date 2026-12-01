-- 1. Schemas
CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS gold;

-- 2. Roles (passwords are set separately, never stored here)
CREATE ROLE etl_writer LOGIN;
CREATE ROLE dbt_transformer LOGIN;
CREATE ROLE mel_analyst LOGIN;

-- 3. Extension used by dbt for typo matching
CREATE EXTENSION IF NOT EXISTS fuzzystrmatch SCHEMA public;

-- 4. Schema access
GRANT USAGE, CREATE ON SCHEMA bronze TO etl_writer;

GRANT USAGE ON SCHEMA bronze TO dbt_transformer;
GRANT USAGE, CREATE ON SCHEMA silver TO dbt_transformer;
GRANT USAGE, CREATE ON SCHEMA gold TO dbt_transformer;

GRANT USAGE ON SCHEMA gold TO mel_analyst;

GRANT etl_writer, dbt_transformer TO CURRENT_USER;

-- 5. Table access, including tables created later
ALTER DEFAULT PRIVILEGES FOR ROLE etl_writer IN SCHEMA bronze
    GRANT SELECT ON TABLES TO dbt_transformer;

ALTER DEFAULT PRIVILEGES FOR ROLE dbt_transformer IN SCHEMA gold
    GRANT SELECT ON TABLES TO mel_analyst;