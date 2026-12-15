-- =====================================================================
-- Production security layer (Snowflake) for the same model layout.
-- DuckDB has no RBAC, so locally the tiers are enforced by schema
-- separation + dbt groups/access + CI guardrail tests. In Snowflake the
-- same tiers are enforced by the warehouse itself.
-- =====================================================================

-- ---------- 1. Roles map 1:1 to schemas / dbt groups ----------
create role if not exists people_analyst;     -- core + analytics (pseudonymized / aggregated)
create role if not exists recruiting_ops;     -- recruiting (masked contact, no comp)
create role if not exists hr_admin;           -- everything incl. hr_restricted
create role if not exists people_transformer; -- dbt service role (writes all schemas)

grant role people_analyst to role recruiting_ops;
grant role recruiting_ops to role hr_admin;

grant usage on schema people.analytics     to role people_analyst;
grant usage on schema people.core          to role people_analyst;
grant usage on schema people.recruiting    to role recruiting_ops;
grant usage on schema people.hr_restricted to role hr_admin;

grant select on future tables in schema people.analytics     to role people_analyst;
grant select on future tables in schema people.core          to role people_analyst;
grant select on future tables in schema people.recruiting    to role recruiting_ops;
grant select on future tables in schema people.hr_restricted to role hr_admin;
-- staging/raw: transformer role only, no human access.

-- ---------- 2. Tag-based dynamic masking (defense in depth) ----------
-- dbt `meta.pii` -> Snowflake object tags (applied via a post-hook / dbt-snowflake `snowflake_tags`)
create tag if not exists people.governance.pii allowed_values 'direct', 'sensitive';

create or replace masking policy people.governance.mask_direct_pii as (val string)
returns string ->
  case
    when is_role_in_session('HR_ADMIN') then val
    when is_role_in_session('RECRUITING_OPS') then regexp_replace(val, '.(?=.{2})', '*')
    else '***MASKED***'
  end;

create or replace masking policy people.governance.mask_comp as (val number)
returns number ->
  case when is_role_in_session('HR_ADMIN') then val else null end;

alter tag people.governance.pii set
  masking policy people.governance.mask_direct_pii,
  masking policy people.governance.mask_comp;

-- ---------- 3. Row access: HR business partners see only their departments ----------
create table if not exists people.governance.hrbp_department_access (
  role_name string, department string
);

create or replace row access policy people.governance.department_scope
as (dept_value string) returns boolean ->
  is_role_in_session('HR_ADMIN')
  or exists (
    select 1 from people.governance.hrbp_department_access a
    where is_role_in_session(a.role_name) and a.department = dept_value
  );

alter table people.hr_restricted.dim_employees_restricted
  add row access policy people.governance.department_scope on (department);

-- ---------- 4. Auditing ----------
-- Who read restricted data in the last 7 days?
select q.user_name, o.value:"objectName"::string as object_name, q.query_start_time
from snowflake.account_usage.access_history q,
     lateral flatten(q.base_objects_accessed) o
where o.value:"objectName"::string ilike 'PEOPLE.HR_RESTRICTED.%'
  and q.query_start_time > dateadd(day, -7, current_timestamp());
