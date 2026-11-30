with source as (

    select *
    from {{ source('bronze', 'airtable_records') }}
    where base_name = 'master_facility_list'
      and table_name = 'master_facility_list'

),

latest as (

    select *
    from source
    where last_seen_at = (select max(last_seen_at) from source)

)

select
    record_id,
    fields->>'facility_id'              as facility_id,
    fields->>'facility_name'            as facility_name,
    fields->>'facility_type'            as facility_type,
    fields->>'facility_level'           as facility_level,
    fields->>'ownership'                as ownership,
    fields->>'operational_status'       as operational_status,
    fields->>'state'                    as state,
    fields->>'lga'                      as lga,
    fields->>'ward'                     as ward,
    (fields->>'latitude')::numeric      as latitude,
    (fields->>'longitude')::numeric     as longitude
from latest
