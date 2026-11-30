-- One row per child per milestone, with its due date and status as of the reporting date.

with children as (

    select child_id, dob, registration_date, facility_id, chw_id
    from {{ ref('int_children') }}

),

schedule as (

    select * from {{ ref('vaccine_schedule') }}

),

doses as (

    select * from {{ ref('int_doses') }}

),

exits as (

    select child_id, min(exit_date) as exit_date
    from {{ ref('int_child_exits') }}
    group by child_id

),

child_milestones as (

    select
        c.child_id,
        c.dob,
        c.registration_date,
        c.facility_id,
        c.chw_id,
        s.milestone,
        s.sort_order,
        s.min_age_days,
        s.overdue_after_days,
        s.defaulter_after_days,
        s.max_age_days,
        s.min_days_after_previous,
        nullif(s.previous_milestone, '')                    as previous_milestone,
        c.dob + s.due_age_days                              as age_due_date
    from children as c
    cross join schedule as s

),

with_doses as (

    select
        cm.*,
        d.child_id is not null                              as has_dose,
        d.dose_date,
        d.dose_source,
        prev.child_id is not null                           as has_previous_dose,
        prev.dose_date                                      as previous_dose_date,
        e.exit_date
    from child_milestones as cm
    left join doses as d
        on cm.child_id = d.child_id and cm.milestone = d.milestone
    left join doses as prev
        on cm.child_id = prev.child_id and cm.previous_milestone = prev.milestone
    left join exits as e
        on cm.child_id = e.child_id

),

with_due as (

    select
        *,
        case
            when previous_milestone is null then age_due_date
            when not has_previous_dose then null
            when previous_dose_date is null then age_due_date      -- previous dose recalled without a date
            else greatest(age_due_date, previous_dose_date + min_days_after_previous)
        end                                                 as due_date,
        {{ as_of_date() }}                                  as as_of_date
    from with_doses

)

select
    child_id,
    milestone,
    sort_order,
    facility_id,
    chw_id,
    dob,
    registration_date,
    due_date,
    due_date + overdue_after_days                           as overdue_from,
    due_date + defaulter_after_days                         as defaulter_from,
    dose_date,
    dose_source,
    case when dose_date is not null and due_date is not null
         then dose_date - due_date end                      as days_late,
    has_dose,
    case
        when has_dose and dose_date is null
            then 'given_date_unknown'
        when dose_date is not null and dose_date <= coalesce(due_date, dose_date) + overdue_after_days
            then 'given_on_time'
        when dose_date is not null
            then 'given_late'
        when exit_date is not null and exit_date <= as_of_date
            then 'exited'
        when due_date is null
            then 'waiting_previous_dose'
        when as_of_date > dob + max_age_days
            then 'missed_aged_out'
        when as_of_date < due_date
            then 'not_yet_due'
        when as_of_date < due_date + overdue_after_days
            then 'due'
        when as_of_date < due_date + defaulter_after_days
            then 'overdue'
        else 'defaulter'
    end                                                     as status,
    as_of_date
from with_due
