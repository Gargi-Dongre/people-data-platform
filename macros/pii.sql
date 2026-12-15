{# ------------------------------------------------------------------
   PII helpers. In Snowflake these become dynamic MASKING POLICIES
   (see snowflake/security.sql); in DuckDB we apply them in-model.
   ------------------------------------------------------------------ #}

{# One-way, salted pseudonym: stable join key, not reversible without the salt #}
{% macro pseudonymize(column) -%}
    substr(sha256(concat('{{ var("pii_hash_salt") }}', '|', lower(trim(cast({{ column }} as varchar))))), 1, 16)
{%- endmacro %}

{# jane.doe@x.com -> j***@x.com #}
{% macro mask_email(column) -%}
    concat(left({{ column }}, 1), '***@', split_part({{ column }}, '@', 2))
{%- endmacro %}

{# Show only last 2 digits #}
{% macro mask_phone(column) -%}
    concat('***-***-**', right(regexp_replace({{ column }}, '[^0-9]', '', 'g'), 2))
{%- endmacro %}

{# k-anonymity: null out a metric when the group is smaller than min_group_size #}
{% macro suppress(metric, group_count) -%}
    case when {{ group_count }} >= {{ var('min_group_size') }} then {{ metric }} end
{%- endmacro %}
