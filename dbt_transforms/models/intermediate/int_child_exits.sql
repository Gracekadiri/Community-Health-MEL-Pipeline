-- Children who left the programme (moved away or died), from the latest such visit.

select
    canonical_child_id   as child_id,
    child_status         as exit_status,
    min(visit_date)      as exit_date
from {{ ref('int_visits') }}
where child_status in ('moved', 'died')
  and canonical_child_id is not null
group by canonical_child_id, child_status
