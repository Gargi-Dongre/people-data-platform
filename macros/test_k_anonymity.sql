{# Generic test: no un-suppressed row may describe fewer than min_group_size people #}
{% test k_anonymous(model, count_column, suppressed_flag='is_suppressed') %}
select *
from {{ model }}
where not {{ suppressed_flag }}
  and {{ count_column }} < {{ var('min_group_size') }}
{% endtest %}
