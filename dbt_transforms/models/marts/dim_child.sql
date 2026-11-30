-- One row per real child. No names or phone numbers: gold is readable by mel_analyst.

with children as (

    select * from {{ ref('int_children') }}

),

penta1 as (

    select child_id, has_dose
    from {{ ref('int_child_schedule') }}
    where milestone = 'penta1'

),

exits as (

    select child_id, exit_status, exit_date
    from {{ ref('int_child_exits') }}

)

select
    c.child_id,
    c.registration_date,
    c.chw_id,
    c.facility_id,
    c.partner_id,
    c.state,
    c.lga,
    c.ward_code,
    c.settlement,
    c.sex,
    date_trunc('month', c.dob)::date                                  as birth_month,
    c.dob_is_estimated,
    {{ as_of_date() }} - c.dob                                        as age_days,
    (({{ as_of_date() }} - c.dob) / 30.4)::int                        as age_months,
    case
        when {{ as_of_date() }} - c.dob < 365 then '0-11 months'
        when {{ as_of_date() }} - c.dob < 730 then '12-23 months'
        else '24+ months'
    end                                                               as age_group,
    ({{ as_of_date() }} - c.dob) < 730 and e.child_id is null         as is_active,
    c.history_source = 'none' and (c.registration_date - c.dob) >= 42 as was_zero_dose_at_registration,
    not p.has_dose and ({{ as_of_date() }} - c.dob) >= 42
        and ({{ as_of_date() }} - c.dob) < 730 and e.child_id is null as is_zero_dose_now,
    c.caregiver_phone_hash is not null                                as has_caregiver_phone,
    c.consent_followup,
    c.is_possible_duplicate,
    c.possible_duplicate_of,
    e.exit_status,
    e.exit_date
from children as c
left join penta1 as p
    on c.child_id = p.child_id
left join exits as e
    on c.child_id = e.child_id
