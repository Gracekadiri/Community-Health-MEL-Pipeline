-- Silver to gold: no doses lost or doubled on the way to the dashboard.
-- 1. Every dose in silver (int_doses) must reach gold (fct_doses). fct_doses joins to
--    dim_child, so a dose for a child missing from dim_child would silently disappear.
-- 2. The monthly mart must count the same doses as fct_doses for the months and
--    facilities it covers. A duplicated target row would double a facility's doses.
-- Returns a row for each check and milestone that doesn't match.

with silver_doses as (

    select milestone, count(*) as dose_count
    from {{ ref('int_doses') }}
    group by milestone

),

gold_doses as (

    select milestone, count(*) as dose_count
    from {{ ref('fct_doses') }}
    group by milestone

),

gold_doses_in_mart_scope as (

    select d.milestone, count(*) as dose_count
    from {{ ref('fct_doses') }} as d
    join {{ ref('dim_facility') }} as f
        on d.facility_id = f.facility_id
    where d.dose_date is not null
      and d.dose_month between date '2025-12-01' and date_trunc('month', {{ as_of_date() }})
    group by d.milestone

),

mart_doses as (

    select 'penta1' as milestone, sum(penta1) as dose_count from {{ ref('mart_facility_monthly') }}
    union all
    select 'penta3', sum(penta3) from {{ ref('mart_facility_monthly') }}
    union all
    select 'mcv1', sum(mcv1) from {{ ref('mart_facility_monthly') }}
    union all
    select 'mcv2', sum(mcv2) from {{ ref('mart_facility_monthly') }}

),

silver_vs_gold as (

    select
        'int_doses vs fct_doses'               as check_name,
        coalesce(s.milestone, g.milestone)     as milestone,
        coalesce(s.dose_count, 0)              as expected,
        coalesce(g.dose_count, 0)              as actual
    from silver_doses as s
    full outer join gold_doses as g
        on s.milestone = g.milestone

),

gold_vs_mart as (

    select
        'fct_doses vs mart_facility_monthly'   as check_name,
        m.milestone,
        coalesce(g.dose_count, 0)              as expected,
        coalesce(m.dose_count, 0)              as actual
    from mart_doses as m
    left join gold_doses_in_mart_scope as g
        on m.milestone = g.milestone

)

select * from silver_vs_gold where expected <> actual
union all
select * from gold_vs_mart where expected <> actual
