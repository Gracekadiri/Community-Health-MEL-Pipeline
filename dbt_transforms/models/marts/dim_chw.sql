select
    c.chw_id,
    c.full_name                as chw_name,
    c.sex,
    c.facility_id,
    c.partner_id,
    c.supervisor_id,
    s.full_name                as supervisor_name,
    s.email                    as supervisor_email,
    c.start_date,
    c.status,
    c.end_date
from {{ ref('stg_airtable__chws') }} as c
left join {{ ref('stg_airtable__staff') }} as s
    on c.supervisor_id = s.staff_id
