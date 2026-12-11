-- Bronze to silver: every Kobo submission in bronze must appear in its staging model.
-- Staging is one row per submission, so the counts must match exactly.
-- Returns a row for each form where they don't.

with bronze_counts as (

    select form_name, count(*) as bronze_rows
    from {{ source('bronze', 'kobo_submissions') }}
    group by form_name

),

staging_counts as (

    select 'registration' as form_name, count(*) as staging_rows from {{ ref('stg_kobo__registrations') }}
    union all
    select 'visit', count(*) from {{ ref('stg_kobo__visits') }}
    union all
    select 'stock', count(*) from {{ ref('stg_kobo__stock') }}

)

select
    coalesce(b.form_name, s.form_name)  as form_name,
    coalesce(b.bronze_rows, 0)          as bronze_rows,
    coalesce(s.staging_rows, 0)         as staging_rows
from bronze_counts as b
full outer join staging_counts as s
    on b.form_name = s.form_name
where coalesce(b.bronze_rows, 0) <> coalesce(s.staging_rows, 0)
