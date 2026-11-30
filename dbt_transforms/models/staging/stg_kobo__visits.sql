with source as (

    select *
    from {{ source('bronze', 'kobo_submissions') }}
    where form_name = 'visit'

)

select
    instance_id,
    load_method,
    submitted_at,
    (payload->>'start')::timestamptz                  as form_started_at,
    (payload->>'visit_date')::date                    as visit_date,
    payload->>'lga'                                   as lga,
    payload->>'facility_id'                           as facility_id,
    payload->>'chw_id'                                as chw_id,
    payload->>'child_id'                              as child_id,
    payload->>'child_name_check'                      as child_name_check,
    payload->>'visit_type'                            as visit_type,
    payload->>'child_status'                          as child_status,
    payload->>'doses_given'                           as doses_given,
    (payload->>'dose_was_due') = 'yes'                as dose_was_due,
    payload->>'missed_reason'                         as missed_reason,
    (payload->>'next_appointment')::date              as next_appointment,
    split_part(payload->>'visit_gps', ' ', 1)::numeric as visit_lat,
    split_part(payload->>'visit_gps', ' ', 2)::numeric as visit_lon
from source
