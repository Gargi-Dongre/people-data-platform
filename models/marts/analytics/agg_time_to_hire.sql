-- Time-to-hire by department x quarter of hire. Suppressed below min_group_size hires.
with hires as (
    select department, cast(date_trunc('quarter', hired_at) as date) as hire_quarter, days_to_hire, days_to_offer
    from {{ ref('fct_applications') }}
    where accepted_offer
)
select
    department,
    hire_quarter,
    count(*)                                                       as hires,
    count(*) < {{ var('min_group_size') }}                         as is_suppressed,
    {{ suppress('median(days_to_hire)', 'count(*)') }}             as median_days_to_hire,
    {{ suppress('quantile_cont(days_to_hire, 0.9)', 'count(*)') }} as p90_days_to_hire,
    {{ suppress('median(days_to_offer)', 'count(*)') }}            as median_days_to_offer
from hires
group by 1, 2
