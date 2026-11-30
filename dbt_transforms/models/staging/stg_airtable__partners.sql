with source as (

    select *
    from {{ source('bronze', 'airtable_records') }}
    where base_name = 'ri_programme'
      and table_name = 'partners'

),

latest as (

    select *
    from source
    where last_seen_at = (select max(last_seen_at) from source)

)

select
    record_id,
    fields->>'partner_id'       as partner_id,
    fields->>'partner_name'     as partner_name,
    fields->>'state'            as state,
    fields->>'lgas_covered'     as lgas_covered
from latest
