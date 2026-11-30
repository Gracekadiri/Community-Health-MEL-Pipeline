with facilities as (

    select * from {{ ref('stg_airtable__facilities') }}

),

programme_facilities as (

    select facility_id, min(partner_id) as partner_id, count(*) as chw_count
    from {{ ref('stg_airtable__chws') }}
    group by facility_id

),

partners as (

    select * from {{ ref('stg_airtable__partners') }}

),

fridge as (

    select distinct on (facility_id) facility_id, has_vaccine_fridge
    from {{ ref('stg_airtable__targets') }}
    order by facility_id, target_year desc

)

select
    f.facility_id,
    f.facility_name,
    f.facility_type,
    f.state,
    f.lga,
    f.ward,
    f.latitude,
    f.longitude,
    p.partner_id,
    pa.partner_name,
    p.chw_count,
    coalesce(fr.has_vaccine_fridge, false) as has_vaccine_fridge
from facilities as f
join programme_facilities as p
    on f.facility_id = p.facility_id
left join partners as pa
    on p.partner_id = pa.partner_id
left join fridge as fr
    on f.facility_id = fr.facility_id
