-- One row per visit submission. Child names are not carried into gold.

with visits as (

    select * from {{ ref('int_visits') }}

),

facilities as (

    select facility_id, latitude, longitude
    from {{ ref('stg_airtable__facilities') }}

),

chws as (

    select chw_id, facility_id as chw_facility_id
    from {{ ref('stg_airtable__chws') }}

)

select
    v.instance_id,
    v.visit_date,
    v.form_started_at,
    v.submitted_at,
    v.load_method,
    v.chw_id,
    v.facility_id,
    v.child_id                                                    as child_id_entered,
    v.canonical_child_id                                          as child_id,
    v.id_match,
    v.is_duplicate_submission,
    v.visit_type,
    v.child_status,
    v.doses_given,
    v.dose_was_due,
    v.missed_reason,
    v.next_appointment,
    v.facility_id <> ch.chw_facility_id                           as is_other_facility,
    round({{ distance_km('f.latitude', 'f.longitude', 'v.visit_lat', 'v.visit_lon') }}::numeric, 1)
                                                                  as km_from_chw_facility,
    {{ distance_km('f.latitude', 'f.longitude', 'v.visit_lat', 'v.visit_lon') }}
        > {{ threshold('gps_max_km_from_facility') }}             as is_gps_out_of_range
from visits as v
left join chws as ch
    on v.chw_id = ch.chw_id
left join facilities as f
    on ch.chw_facility_id = f.facility_id
