-- One row per facility, week and vaccine, with reconciliation and weeks of stock left.

with stock as (

    select *
    from (
        select
            *,
            row_number() over (
                partition by facility_id, week_start
                order by submitted_at desc, instance_id
            ) as rn
        from {{ ref('stg_kobo__stock') }}
    ) latest_report
    where rn = 1

),

unpivoted as (

    select facility_id, week_start, has_fridge, fridge_working, temp_alarms, submitted_at,
           'penta' as vaccine,
           penta_opening as opening, penta_received as received, penta_used as used,
           penta_wasted as wasted, penta_closing as closing, penta_stockout_days as stockout_days
    from stock
    union all
    select facility_id, week_start, has_fridge, fridge_working, temp_alarms, submitted_at,
           'measles',
           measles_opening, measles_received, measles_used,
           measles_wasted, measles_closing, measles_stockout_days
    from stock

),

with_usage as (

    select
        *,
        greatest(opening + received - used - wasted, 0)               as expected_closing,
        avg(used + wasted) over (
            partition by facility_id, vaccine
            order by week_start
            rows between 3 preceding and current row
        )                                                              as avg_weekly_use_4wk,
        sum(used) over (
            partition by facility_id, vaccine
            order by week_start
            rows between 3 preceding and current row
        )                                                              as used_4wk,
        sum(wasted) over (
            partition by facility_id, vaccine
            order by week_start
            rows between 3 preceding and current row
        )                                                              as wasted_4wk
    from unpivoted

)

select
    facility_id,
    week_start,
    vaccine,
    opening,
    received,
    used,
    wasted,
    closing,
    expected_closing,
    closing - expected_closing                                         as reconciliation_gap,
    stockout_days,
    has_fridge,
    fridge_working,
    temp_alarms,
    round(avg_weekly_use_4wk, 2)                                       as avg_weekly_use_4wk,
    case when avg_weekly_use_4wk > 0
         then round(closing * 7 / avg_weekly_use_4wk, 1) end           as days_of_stock,
    case when used > 0 then round(100.0 * wasted / used, 1) end        as wastage_pct,
    case when used_4wk > 0 then round(100.0 * wasted_4wk / used_4wk, 1) end as wastage_pct_4wk,
    submitted_at
from with_usage
