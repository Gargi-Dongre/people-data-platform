{# Use the custom schema name as-is (staging, core, recruiting, hr_restricted, analytics)
   so the schemas map 1:1 to access tiers / warehouse roles. #}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}{{ target.schema }}{%- else -%}{{ custom_schema_name | trim }}{%- endif -%}
{%- endmacro %}
