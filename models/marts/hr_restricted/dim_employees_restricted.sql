-- Full-fidelity employee record (PII + compensation).
-- Warehouse access: HR_ADMIN / TOTAL_REWARDS roles only (see snowflake/security.sql).
select
    employee_id,
    {{ pseudonymize('employee_id') }}  as employee_key,  -- only HR can re-link pseudonyms to people
    candidate_id,
    first_name,
    last_name,
    work_email,
    personal_phone,
    home_address,
    date_of_birth,
    department,
    job_title,
    job_level,
    location,
    manager_id,
    hire_date,
    termination_date,
    termination_reason,
    is_active,
    base_salary
from {{ ref('stg_employees') }}
