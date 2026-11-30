with source as (

    select *
    from {{ source('bronze', 'airtable_records') }}
    where base_name = 'ri_programme'
      and table_name = 'staff'

),

latest as (

    select *
    from source
    where last_seen_at = (select max(last_seen_at) from source)

)

select
    record_id,
    fields->>'staff_id'                             as staff_id,
    fields->>'full_name'                            as full_name,
    fields->>'role'                                 as role,
    fields->>'partner_id'                           as partner_id,
    fields->>'state'                                as state,
    fields->>'lga'                                  as lga,
    fields->>'email'                                as email,
    coalesce((fields->>'active')::boolean, false)   as is_active
from latest
