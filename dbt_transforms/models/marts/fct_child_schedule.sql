select
    s.child_id,
    s.milestone,
    s.sort_order,
    s.facility_id,
    s.chw_id,
    c.lga,
    c.state,
    c.ward_code,
    c.settlement,
    c.is_active,
    s.due_date,
    s.overdue_from,
    s.defaulter_from,
    s.dose_date,
    s.dose_source,
    s.days_late,
    s.status,
    s.status in ('overdue', 'defaulter')                         as needs_follow_up,
    case when s.status in ('overdue', 'defaulter')
         then s.as_of_date - s.due_date end                      as days_overdue,
    s.as_of_date
from {{ ref('int_child_schedule') }} as s
join {{ ref('dim_child') }} as c
    on s.child_id = c.child_id
