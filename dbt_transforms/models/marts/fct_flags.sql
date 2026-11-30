-- The follow-up list: one row per open issue as of the reporting date, with the
-- recommended action and owner from the action_rules seed.

{% set as_of = as_of_date() %}

with children as (

    select * from {{ ref('dim_child') }}

),

schedule as (

    select * from {{ ref('fct_child_schedule') }}

),

chws as (

    select * from {{ ref('dim_chw') }}

),

latest_stock as (

    select *
    from (
        select
            *,
            row_number() over (partition by facility_id, vaccine order by week_start desc) as rn
        from {{ ref('fct_stock_weekly') }}
        where week_start <= {{ as_of }}
    ) ranked
    where rn = 1

),

monthly as (

    select
        facility_id,
        sum(penta1) as penta1,
        sum(penta3) as penta3
    from {{ ref('mart_facility_monthly') }}
    where month_start >= date_trunc('month', {{ as_of }}) - interval '3 months'
    group by facility_id

),

chw_last_activity as (

    select chw_id, max(activity_date) as last_activity
    from (
        select chw_id, visit_date as activity_date from {{ ref('fct_visits') }}
        union all
        select chw_id, registration_date from {{ ref('int_children') }}
    ) activity
    group by chw_id

),

issues as (

    -- R01 / R02: children overdue or defaulting on a dose
    select
        case when s.status = 'overdue' then 'R01' else 'R02' end      as rule_id,
        'child'                                                        as entity_type,
        s.child_id                                                     as entity_id,
        s.facility_id,
        s.chw_id,
        s.milestone || ' ' || s.days_overdue || ' days past due'       as finding
    from schedule as s
    join children as c
        on s.child_id = c.child_id
    where s.needs_follow_up
      and s.is_active
      and not (s.milestone = 'penta1' and c.is_zero_dose_now)   -- covered by R03

    union all

    -- R03: zero-dose children registered more than 4 weeks ago
    select 'R03', 'child', c.child_id, c.facility_id, c.chw_id,
           'no Penta 1, registered ' || ({{ as_of }} - c.registration_date) || ' days ago'
    from children as c
    where c.is_zero_dose_now and {{ as_of }} - c.registration_date > 28

    union all

    -- R04: active CHWs with no visits in the inactivity window
    select 'R04', 'chw', ch.chw_id, ch.facility_id, ch.chw_id,
           'no visits or registrations since ' || coalesce(a.last_activity::text, 'joining')
    from chws as ch
    left join chw_last_activity as a
        on ch.chw_id = a.chw_id
    where ch.status = 'active'
      and coalesce(a.last_activity, date '2000-01-01') < {{ as_of }} - {{ threshold('chw_inactive_days') }}::int

    union all

    -- R05: low stock (latest weekly report)
    select 'R05', 'facility', ls.facility_id || ':' || ls.vaccine, ls.facility_id, null,
           ls.vaccine || ' ' || ls.days_of_stock || ' days of stock left'
    from latest_stock as ls
    where ls.is_low_stock and not ls.had_stockout

    union all

    -- R06: stockout (latest weekly report)
    select 'R06', 'facility', ls.facility_id || ':' || ls.vaccine, ls.facility_id, null,
           ls.vaccine || ' out of stock ' || ls.stockout_days || ' days in week of ' || ls.week_start
    from latest_stock as ls
    where ls.had_stockout

    union all

    -- R07: fridge not working or temperature alarms (latest weekly report)
    select 'R07', 'facility', ls.facility_id, ls.facility_id, null,
           case when not ls.fridge_working then 'fridge not working'
                else ls.temp_alarms || ' temperature alarms' end
    from latest_stock as ls
    where ls.vaccine = 'penta'
      and ls.has_fridge
      and (not ls.fridge_working or ls.temp_alarms > 0)

    union all

    -- R08: high wastage over the last 4 weeks (latest weekly report)
    select 'R08', 'facility', ls.facility_id || ':' || ls.vaccine, ls.facility_id, null,
           ls.vaccine || ' wastage ' || ls.wastage_pct_4wk || '% over 4 weeks'
    from latest_stock as ls
    where ls.is_high_wastage

    union all

    -- R09: Penta 1 to Penta 3 dropout above the maximum over the last 3 months
    select 'R09', 'facility', m.facility_id, m.facility_id, null,
           'Penta dropout ' || round(100.0 * (m.penta1 - m.penta3) / m.penta1, 0) || '% over 3 months'
    from monthly as m
    where m.penta1 >= 10
      and 100.0 * (m.penta1 - m.penta3) / m.penta1 > {{ threshold('dropout_max_pct') }}

    union all

    -- R11: possible duplicate registrations waiting for confirmation
    select 'R11', 'child', c.child_id, c.facility_id, c.chw_id,
           'may be the same child as ' || c.possible_duplicate_of
    from children as c
    where c.is_possible_duplicate and c.is_active

    union all

    -- R12: impossible records
    select 'R12', 'child', d.child_id, d.facility_id, d.chw_id,
           d.milestone || ' given before the minimum age'
    from {{ ref('fct_doses') }} as d
    join {{ ref('int_children') }} as ic
        on d.child_id = ic.child_id
    join {{ ref('vaccine_schedule') }} as vs
        on d.milestone = vs.milestone
    where d.dose_date < ic.dob + vs.min_age_days
      and d.dose_source = 'visit'
      and not ic.dob_is_estimated
    union all
    select 'R12', 'child', ic.child_id, ic.facility_id, ic.chw_id,
           'date of birth is after the registration date'
    from {{ ref('int_children') }} as ic
    where ic.dob > ic.registration_date

    union all

    -- R13: visits whose child ID could not be matched
    select 'R13', 'visit', v.instance_id, v.facility_id, v.chw_id,
           'child ID ' || v.child_id_entered || ' not found'
    from {{ ref('fct_visits') }} as v
    where v.id_match = 'unmatched'

    union all

    -- R14: visits logged too far from the CHW's facility (last 30 days)
    select 'R14', 'visit', v.instance_id, v.facility_id, v.chw_id,
           'logged ' || v.km_from_chw_facility || ' km from the facility'
    from {{ ref('fct_visits') }} as v
    where v.is_gps_out_of_range
      and v.visit_date > {{ as_of }} - 30

    union all

    -- R17: active children still assigned to a CHW who has left
    select 'R17', 'child', c.child_id, c.facility_id, c.chw_id,
           'CHW ' || c.chw_id || ' left on ' || ch.end_date
    from children as c
    join chws as ch
        on c.chw_id = ch.chw_id
    where c.is_active and ch.status = 'left'

)

select
    {{ as_of }}                     as as_of_date,
    i.rule_id,
    r.issue,
    r.category,
    i.entity_type,
    i.entity_id,
    i.facility_id,
    f.lga,
    f.state,
    i.chw_id,
    ch.supervisor_id,
    i.finding,
    r.recommended_action,
    r.owner_role
from issues as i
join {{ ref('action_rules') }} as r
    on i.rule_id = r.rule_id
left join {{ ref('dim_facility') }} as f
    on i.facility_id = f.facility_id
left join chws as ch
    on i.chw_id = ch.chw_id
