with days as (

    select generate_series(date '2024-01-01', date '2027-12-31', interval '1 day')::date as date_day

)

select
    date_day,
    date_trunc('week', date_day)::date                         as week_start,
    date_trunc('month', date_day)::date                        as month_start,
    date_trunc('quarter', date_day)::date                      as quarter_start,
    extract(year from date_day)::int                           as year,
    extract(quarter from date_day)::int                        as quarter,
    extract(month from date_day)::int                          as month,
    to_char(date_day, 'Mon YYYY')                              as month_label,
    'Q' || extract(quarter from date_day) || ' ' || extract(year from date_day) as quarter_label,
    extract(isoyear from date_day)::int                        as epi_year,
    extract(week from date_day)::int                           as epi_week,
    case when extract(month from date_day) between 5 and 10
         then 'rainy' else 'dry' end                           as season
from days
