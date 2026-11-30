with registrations as (

    select
        child_id,
        facility_id,
        sex,
        registration_date,
        instance_id,
        coalesce(dob, registration_date - age_months_est * 30) as dob_best,
        caregiver_phone_hash,
        lower(split_part(child_name, ' ', 1))                    as first_name,
        lower(split_part(child_name, ' ', 2))                    as family_name
    from {{ ref('stg_kobo__registrations') }}

),

unique_ids as (

    select *
    from (
        select
            *,
            row_number() over (
                partition by child_id
                order by registration_date, instance_id
            ) as rn
        from registrations
    ) ranked
    where rn = 1

),

candidate_pairs as (

    select
        later.child_id,
        earlier.child_id                    as earlier_child_id,
        earlier.registration_date           as earlier_registration_date,
        (
            later.caregiver_phone_hash = earlier.caregiver_phone_hash
            and left(later.first_name, 2) = left(earlier.first_name, 2)
        )                                   as is_strong
    from unique_ids as later
    join unique_ids as earlier
        on  later.facility_id = earlier.facility_id
        and later.sex = earlier.sex
        and (earlier.registration_date, earlier.child_id) < (later.registration_date, later.child_id)
        and abs(later.dob_best - earlier.dob_best) <= 30
    where
        (
            later.caregiver_phone_hash = earlier.caregiver_phone_hash
            and left(later.first_name, 2) = left(earlier.first_name, 2)
        )
        or (
            left(later.first_name, 3) = left(earlier.first_name, 3)
            and left(later.family_name, 3) = left(earlier.family_name, 3)
        )

),

best_match as (

    select *
    from (
        select
            *,
            row_number() over (
                partition by child_id
                order by is_strong desc, earlier_registration_date
            ) as rn
        from candidate_pairs
    ) ranked
    where rn = 1

)

select
    u.child_id,
    case when m.is_strong then m.earlier_child_id else u.child_id end  as canonical_child_id,
    case
        when m.is_strong then 'merged_duplicate'
        when m.child_id is not null then 'possible_duplicate'
        else 'unique'
    end                                                                 as match_status,
    m.earlier_child_id                                                  as matched_child_id
from unique_ids as u
left join best_match as m
    on u.child_id = m.child_id
