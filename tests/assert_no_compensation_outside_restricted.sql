-- Run after every governed model is built (information_schema has no lineage of its own):
-- depends_on: {{ ref('dim_employees') }}
-- depends_on: {{ ref('fct_applications') }}
-- depends_on: {{ ref('fct_interviews') }}
-- depends_on: {{ ref('rpt_candidate_pipeline') }}
-- depends_on: {{ ref('agg_hiring_funnel') }}
-- depends_on: {{ ref('agg_time_to_hire') }}
-- depends_on: {{ ref('agg_attrition') }}
-- depends_on: {{ ref('agg_comp_bands') }}
-- Guardrail: individual-level compensation must not appear in core or recruiting.
-- (analytics may contain suppressed, aggregated percentiles only.)
select table_schema, table_name, column_name
from information_schema.columns
where table_schema in ('core', 'recruiting')
  and regexp_matches(lower(column_name), '(salary|bonus|compensation|equity)')
