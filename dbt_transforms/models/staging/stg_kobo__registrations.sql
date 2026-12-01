with source as (

    select *
    from {{ source('bronze', 'kobo_submissions') }}
    where form_name = 'registration'

)

select
    instance_id,
    load_method,
    submitted_at,
    payload->>'child_id'                              as child_id,
    payload->>'chw_id'                                as chw_id,
    payload->>'facility_id'                           as facility_id,
    payload->>'lga'                                   as lga,
    payload->>'ward'                                  as ward_code,
    payload->>'settlement'                            as settlement,
    (payload->>'registration_date')::date             as registration_date,
    payload->>'child_name'                            as child_name,
    payload->>'sex'                                   as sex,
    (payload->>'dob_known') = 'yes'                   as dob_known,
    (payload->>'dob')::date                           as dob,
    (payload->>'age_months_est')::int                 as age_months_est,
    payload->>'caregiver_name'                        as caregiver_name,
    payload->>'caregiver_relationship'                as caregiver_relationship,
    case when payload->>'caregiver_phone' is not null
         then encode(sha256(convert_to('{{ env_var("PII_HASH_KEY") | trim }}' || (payload->>'caregiver_phone'), 'UTF8')), 'hex')
    end                                               as caregiver_phone_hash,
    (payload->>'consent_followup') = 'yes'            as consent_followup,
    payload->>'history/history_source'                as history_source,
    payload->>'history/prior_doses'                   as prior_doses,
    (payload->>'history/penta1_date')::date           as prior_penta1_date,
    (payload->>'history/penta3_date')::date           as prior_penta3_date,
    (payload->>'history/mcv1_date')::date             as prior_mcv1_date,
    (payload->>'history/mcv2_date')::date             as prior_mcv2_date,
    split_part(payload->>'household_gps', ' ', 1)::numeric as household_lat,
    split_part(payload->>'household_gps', ' ', 2)::numeric as household_lon
from source
