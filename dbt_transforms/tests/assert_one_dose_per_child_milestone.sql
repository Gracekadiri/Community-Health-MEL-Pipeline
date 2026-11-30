select child_id, milestone, count(*)
from {{ ref('int_doses') }}
group by child_id, milestone
having count(*) > 1
