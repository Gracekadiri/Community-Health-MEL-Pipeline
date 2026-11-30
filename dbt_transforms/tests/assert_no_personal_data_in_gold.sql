-- Gold is readable by mel_analyst, so it must never contain child or caregiver names or phones.
select table_name, column_name
from information_schema.columns
where table_schema = 'gold'
  and (
        column_name in ('child_name', 'caregiver_name', 'caregiver_phone', 'child_name_check')
     or column_name like '%phone_hash%'
  )
