-- One row per child per milestone dose: the earliest recorded date from a visit or the
-- child's card/recall history at registration.

with children as (

    select * from {{ ref('int_children') }}

),

visit_doses as (

    select
        v.canonical_child_id                         as child_id,
        trim(dose)                                   as milestone,
        v.visit_date                                 as dose_date,
        'visit'                                      as dose_source,
        v.instance_id                                as visit_instance_id,
        v.chw_id,
        v.facility_id,
        v.visit_type
    from {{ ref('int_visits') }} as v
    cross join lateral unnest(string_to_array(v.doses_given, ' ')) as dose
    where v.child_status = 'present'
      and v.id_match <> 'unmatched'
      and not v.is_duplicate_submission
      and v.doses_given <> 'none'

),

prior_doses as (

    select
        c.child_id,
        trim(dose)                                   as milestone,
        case trim(dose)
            when 'penta1' then c.prior_penta1_date
            when 'penta3' then c.prior_penta3_date
            when 'mcv1'   then c.prior_mcv1_date
            when 'mcv2'   then c.prior_mcv2_date
        end                                          as dose_date,
        c.history_source                             as dose_source,
        null::text                                   as visit_instance_id,
        c.chw_id,
        c.facility_id,
        null::text                                   as visit_type
    from children as c
    cross join lateral unnest(string_to_array(c.prior_doses, ' ')) as dose
    where c.prior_doses <> ''

),

all_doses as (

    select * from visit_doses
    union all
    select * from prior_doses

),

ranked as (

    select
        *,
        row_number() over (
            partition by child_id, milestone
            order by dose_date nulls last, dose_source
        ) as rn,
        count(*) over (partition by child_id, milestone) as times_recorded
    from all_doses

)

select
    child_id,
    milestone,
    dose_date,
    dose_source,
    visit_instance_id,
    chw_id,
    facility_id,
    visit_type,
    times_recorded
from ranked
where rn = 1
