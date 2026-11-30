{% macro threshold(name) -%}
    (select value from {{ ref('thresholds') }} where threshold_name = '{{ name }}')
{%- endmacro %}
