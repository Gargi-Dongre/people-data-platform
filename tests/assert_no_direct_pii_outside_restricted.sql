-- Run after every governed model is built (information_schema has no lineage of its own):
-- depends_on: {{ ref('dim_employees') }}
-- depends_on: {{ ref('fct_applications') }}
-- depends_on: {{ ref('fct_interviews') }}
-- depends_on: {{ ref('rpt_candidate_pipeline') }}
-- depends_on: {{ ref('agg_hiring_funnel') }}
-- depends_on: {{ ref('agg_time_to_hire') }}
-- depends_on: {{ ref('agg_attrition') }}
-- depends_on: {{ ref('agg_comp_bands') }}
-- Guardrail: direct-identifier columns may only exist in staging, recruiting (masked) and hr_restricted.
-- If anyone adds e.g. `email` or `first_name` to a core/analytics model, the build fails.
select table_schema, table_name, column_name
from information_schema.columns
where table_schema in ('core', 'analytics')
  and regexp_matches(lower(column_name),
        '(first_name|last_name|email|phone|address|date_of_birth|dob|linkedin|feedback|notes|ssn)')
