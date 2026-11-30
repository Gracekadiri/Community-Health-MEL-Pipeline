select
    s.*,
    s.days_of_stock < {{ threshold('low_stock_days') }}           as is_low_stock,
    s.stockout_days > 0                                           as had_stockout,
    s.wastage_pct_4wk > case s.vaccine
                         when 'penta' then {{ threshold('wastage_max_pct_penta') }}
                         else {{ threshold('wastage_max_pct_measles') }}
                     end                                           as is_high_wastage,
    s.reconciliation_gap <> 0                                     as has_reconciliation_gap,
    f.lga,
    f.state
from {{ ref('int_stock_weekly') }} as s
join {{ ref('dim_facility') }} as f
    on s.facility_id = f.facility_id
