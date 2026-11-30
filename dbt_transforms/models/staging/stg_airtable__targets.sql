with source as (

    select *
    from {{ source('bronze', 'airtable_records') }}
    where base_name = 'ri_programme'
      and table_name = 'phc_targets'

),

latest as (

    select *
    from source
    where last_seen_at = (select max(last_seen_at) from source)

)

select
    record_id,
    fields->>'target_id'                                        as target_id,
    fields->>'facility_id'                                      as facility_id,
    (fields->>'year')::int                                      as target_year,
    (fields->>'catchment_population')::int                      as catchment_population,
    (fields->>'annual_target_infants')::int                     as annual_target_infants,
    (fields->>'monthly_target_infants')::int                    as monthly_target_infants,
    (fields->>'target_penta3_coverage_pct')::int                as target_penta3_coverage_pct,
    (fields->>'target_mcv1_coverage_pct')::int                  as target_mcv1_coverage_pct,
    coalesce((fields->>'has_vaccine_fridge')::boolean, false)   as has_vaccine_fridge
from latest
