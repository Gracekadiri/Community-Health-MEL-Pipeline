with source as (

    select *
    from {{ source('bronze', 'airtable_records') }}
    where base_name = 'ri_programme'
      and table_name = 'chw_roster'

),

latest as (

    select *
    from source
    where last_seen_at = (select max(last_seen_at) from source)

)

select
    record_id,
    fields->>'chw_id'                   as chw_id,
    fields->>'full_name'                as full_name,
    fields->>'sex'                      as sex,
    fields->>'facility_id'              as facility_id,
    fields->>'partner_id'               as partner_id,
    fields->>'supervisor_id'            as supervisor_id,
    (fields->>'start_date')::date       as start_date,
    fields->>'status'                   as status,
    (fields->>'end_date')::date         as end_date
from latest
