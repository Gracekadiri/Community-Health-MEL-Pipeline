with visits as (

    select * from {{ ref('stg_kobo__visits') }}

),

id_map as (

    select * from {{ ref('int_child_id_map') }}

),

children as (

    select child_id, facility_id from {{ ref('int_children') }}

),

exact_matches as (

    select
        v.instance_id,
        m.canonical_child_id,
        'exact' as id_match
    from visits as v
    join id_map as m
        on v.child_id = m.child_id

),

typo_candidates as (

    select
        v.instance_id,
        c.child_id                                         as canonical_child_id,
        count(*) over (partition by v.instance_id)         as n_candidates
    from visits as v
    join children as c
        on  v.facility_id = c.facility_id
        and levenshtein(v.child_id, c.child_id) = 1
    where not exists (
        select 1 from id_map as m where m.child_id = v.child_id
    )

),

typo_matches as (

    select
        instance_id,
        canonical_child_id,
        'typo_corrected' as id_match
    from typo_candidates
    where n_candidates = 1

),

all_matches as (

    select * from exact_matches
    union all
    select * from typo_matches

),

matched_visits as (

    select
        v.*,
        am.canonical_child_id,
        coalesce(am.id_match, 'unmatched') as id_match
    from visits as v
    left join all_matches as am
        on v.instance_id = am.instance_id

)

select
    *,
    row_number() over (
        partition by coalesce(canonical_child_id, child_id), visit_date, chw_id, doses_given, child_status
        order by submitted_at, instance_id
    ) > 1 as is_duplicate_submission
from matched_visits
