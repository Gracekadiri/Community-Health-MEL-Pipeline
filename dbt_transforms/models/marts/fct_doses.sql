select
    d.child_id,
    d.milestone,
    d.dose_date,
    date_trunc('month', d.dose_date)::date      as dose_month,
    d.dose_source,
    d.visit_type,
    d.chw_id,
    d.facility_id,
    c.lga,
    c.state,
    c.sex,
    s.days_late,
    s.status = 'given_on_time'                  as is_timely,
    d.times_recorded > 1                        as recorded_more_than_once
from {{ ref('int_doses') }} as d
join {{ ref('dim_child') }} as c
    on d.child_id = c.child_id
left join {{ ref('int_child_schedule') }} as s
    on d.child_id = s.child_id and d.milestone = s.milestone
