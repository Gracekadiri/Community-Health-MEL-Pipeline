with registrations as (

    select
        *,
        row_number() over (
            partition by child_id
            order by registration_date, instance_id
        ) as rn
    from {{ ref('stg_kobo__registrations') }}

),

id_map as (

    select * from {{ ref('int_child_id_map') }}

),

chws as (

    select * from {{ ref('stg_airtable__chws') }}

),

facilities as (

    select * from {{ ref('stg_airtable__facilities') }}

)

select
    r.child_id,
    r.registration_date,
    r.chw_id,
    c.partner_id,
    r.facility_id,
    f.state,
    f.lga,
    r.ward_code,
    r.settlement,
    r.child_name,
    r.sex,
    coalesce(r.dob, r.registration_date - r.age_months_est * 30)   as dob,
    r.dob is null                                                   as dob_is_estimated,
    r.caregiver_phone_hash,
    r.consent_followup,
    r.history_source,
    coalesce(r.prior_doses, '')                                     as prior_doses,
    r.prior_penta1_date,
    r.prior_penta3_date,
    r.prior_mcv1_date,
    r.prior_mcv2_date,
    m.match_status = 'possible_duplicate'                           as is_possible_duplicate,
    case when m.match_status = 'possible_duplicate'
         then m.matched_child_id end                                as possible_duplicate_of,
    r.household_lat,
    r.household_lon
from registrations as r
join id_map as m
    on r.child_id = m.child_id
left join chws as c
    on r.chw_id = c.chw_id
left join facilities as f
    on r.facility_id = f.facility_id
where r.rn = 1
  and m.match_status <> 'merged_duplicate'
