with source as (

    select *
    from {{ source('bronze', 'kobo_submissions') }}
    where form_name = 'stock'

)

select
    instance_id,
    load_method,
    submitted_at,
    (payload->>'week_start')::date                              as week_start,
    payload->>'lga'                                             as lga,
    payload->>'facility_id'                                     as facility_id,
    payload->>'reporter_name'                                   as reporter_name,
    (payload->>'has_fridge') = 'yes'                            as has_fridge,
    (payload->>'stock_penta/penta_opening')::int                as penta_opening,
    (payload->>'stock_penta/penta_received')::int               as penta_received,
    (payload->>'stock_penta/penta_used')::int                   as penta_used,
    (payload->>'stock_penta/penta_wasted')::int                 as penta_wasted,
    (payload->>'stock_penta/penta_closing')::int                as penta_closing,
    (payload->>'stock_penta/penta_stockout_days')::int          as penta_stockout_days,
    (payload->>'stock_measles/measles_opening')::int            as measles_opening,
    (payload->>'stock_measles/measles_received')::int           as measles_received,
    (payload->>'stock_measles/measles_used')::int               as measles_used,
    (payload->>'stock_measles/measles_wasted')::int             as measles_wasted,
    (payload->>'stock_measles/measles_closing')::int            as measles_closing,
    (payload->>'stock_measles/measles_stockout_days')::int      as measles_stockout_days,
    (payload->>'fridge_working') = 'yes'                        as fridge_working,
    (payload->>'temp_alarms')::int                              as temp_alarms
from source
