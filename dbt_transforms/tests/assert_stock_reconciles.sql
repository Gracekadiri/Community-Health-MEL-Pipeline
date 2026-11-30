-- Warn when more than 10% of weekly stock reports don't add up (opening + received - used - wasted).
{{ config(severity='warn') }}

select
    count(*) filter (where reconciliation_gap <> 0) as reports_with_gap,
    count(*)                                         as reports
from {{ ref('int_stock_weekly') }}
having count(*) filter (where reconciliation_gap <> 0) > 0.1 * count(*)
