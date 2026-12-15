-- Salary bands by department x level for active employees.
-- The classic re-identification risk: a level with 2 people reveals both salaries.
-- Cells under min_group_size are suppressed entirely.
select
    department,
    job_level,
    count(*)                                                            as headcount,
    count(*) < {{ var('min_group_size') }}                              as is_suppressed,
    {{ suppress('round(quantile_cont(base_salary, 0.25), -3)', 'count(*)') }} as p25_base_salary,
    {{ suppress('round(median(base_salary), -3)', 'count(*)') }}             as median_base_salary,
    {{ suppress('round(quantile_cont(base_salary, 0.75), -3)', 'count(*)') }} as p75_base_salary
from {{ ref('stg_employees') }}
where is_active
group by 1, 2
