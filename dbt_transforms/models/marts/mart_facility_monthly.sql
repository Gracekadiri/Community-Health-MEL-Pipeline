-- Facility x month immunisation summary, in the layout of the monthly DHIS2 (NHMIS) report.
-- Counts every dose with a known date: given during CHW contacts or recorded from a vaccination card.

with months as (

    select distinct month_start
    from {{ ref('dim_date') }}
    where month_start between date '2025-12-01' and date_trunc('month', {{ as_of_date() }})

),

facility_months as (

    select f.facility_id, f.lga, f.state, m.month_start
    from {{ ref('dim_facility') }} as f
    cross join months as m

),

doses as (

    select
        facility_id,
        dose_month,
        count(*) filter (where milestone = 'penta1')                                        as penta1,
        count(*) filter (where milestone = 'penta3')                                        as penta3,
        count(*) filter (where milestone = 'mcv1')                                          as mcv1,
        count(*) filter (where milestone = 'mcv2')                                          as mcv2,
        count(*) filter (where milestone = 'penta3' and visit_type = 'fixed_session')       as penta3_fixed,
        count(*) filter (where milestone = 'penta3' and visit_type <> 'fixed_session')      as penta3_outreach,
        count(*) filter (where milestone = 'mcv1' and visit_type = 'fixed_session')         as mcv1_fixed,
        count(*) filter (where milestone = 'mcv1' and visit_type <> 'fixed_session')        as mcv1_outreach
    from {{ ref('fct_doses') }}
    where dose_date is not null
    group by facility_id, dose_month

),

targets as (

    select facility_id, target_year, monthly_target_infants
    from {{ ref('stg_airtable__targets') }}

)

select
    fm.facility_id,
    fm.lga,
    fm.state,
    fm.month_start,
    coalesce(d.penta1, 0)                                         as penta1,
    coalesce(d.penta3, 0)                                         as penta3,
    coalesce(d.mcv1, 0)                                           as mcv1,
    coalesce(d.mcv2, 0)                                           as mcv2,
    coalesce(d.penta3_fixed, 0)                                   as penta3_fixed,
    coalesce(d.penta3_outreach, 0)                                as penta3_outreach,
    coalesce(d.mcv1_fixed, 0)                                     as mcv1_fixed,
    coalesce(d.mcv1_outreach, 0)                                  as mcv1_outreach,
    t.monthly_target_infants                                      as target_infants,
    round(100.0 * coalesce(d.penta3, 0) / nullif(t.monthly_target_infants, 0), 1) as penta3_coverage_pct,
    round(100.0 * coalesce(d.mcv1, 0) / nullif(t.monthly_target_infants, 0), 1)   as mcv1_coverage_pct
from facility_months as fm
left join doses as d
    on fm.facility_id = d.facility_id and fm.month_start = d.dose_month
left join targets as t
    on fm.facility_id = t.facility_id and extract(year from fm.month_start) = t.target_year
