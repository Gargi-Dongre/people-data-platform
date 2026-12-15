-- Pseudonymized employee dimension: safe for broad internal analytics.
-- No names, contact info, DOB, or compensation. Dates coarsened to month
-- to reduce re-identification risk.
select
    {{ pseudonymize('employee_id') }}                         as employee_key,
    {{ pseudonymize('manager_id') }}                          as manager_key,
    department,
    job_title,
    job_level,
    location,
    cast(date_trunc('month', hire_date) as date)                          as hire_month,
    cast(date_trunc('month', termination_date) as date)                   as termination_month,
    split_part(termination_reason, ' - ', 1)                  as termination_type,  -- Voluntary / Involuntary only
    is_active,
    date_diff('day', hire_date, coalesce(termination_date, current_date)) as tenure_days,
    candidate_id is not null                                  as hired_via_ats
from {{ ref('stg_employees') }}
