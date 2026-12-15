-- Quarterly attrition by department (voluntary vs involuntary).
-- Rates suppressed when average headcount is below min_group_size.
with quarters as (
    select cast(q as date) as quarter_start, cast(q + interval 3 month - interval 1 day as date) as quarter_end
    from generate_series(timestamp '2023-01-01', date_trunc('quarter', current_date) - interval 3 month, interval 3 month) t(q)
),
emp as (
    select department, hire_date, termination_date, split_part(termination_reason, ' - ', 1) as term_type
    from {{ ref('stg_employees') }}
),
q as (
    select
        e.department,
        qs.quarter_start,
        count(*) filter (where e.hire_date <= qs.quarter_start
                           and (e.termination_date is null or e.termination_date > qs.quarter_start)) as headcount_start,
        count(*) filter (where e.hire_date <= qs.quarter_end
                           and (e.termination_date is null or e.termination_date > qs.quarter_end))   as headcount_end,
        count(*) filter (where e.termination_date between qs.quarter_start and qs.quarter_end)          as terminations,
        count(*) filter (where e.termination_date between qs.quarter_start and qs.quarter_end
                           and e.term_type = 'Voluntary')                                               as voluntary_terminations
    from quarters qs
    cross join emp e
    group by 1, 2
)
select
    department,
    quarter_start,
    headcount_start,
    headcount_end,
    (headcount_start + headcount_end) / 2.0                                         as avg_headcount,
    (headcount_start + headcount_end) / 2.0 < {{ var('min_group_size') }}           as is_suppressed,
    {{ suppress('terminations', '(headcount_start + headcount_end) / 2.0') }}       as terminations,
    {{ suppress('voluntary_terminations', '(headcount_start + headcount_end) / 2.0') }} as voluntary_terminations,
    {{ suppress('round(100.0 * terminations / nullif((headcount_start + headcount_end) / 2.0, 0), 2)',
                '(headcount_start + headcount_end) / 2.0') }}                       as attrition_rate_pct,
    {{ suppress('round(400.0 * terminations / nullif((headcount_start + headcount_end) / 2.0, 0), 1)',
                '(headcount_start + headcount_end) / 2.0') }}                       as annualized_attrition_pct
from q
