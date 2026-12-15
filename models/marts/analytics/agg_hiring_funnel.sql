-- Funnel conversion by quarter x source. Aggregate-only, k-anonymity suppressed.
with base as (
    select
        applied_quarter,
        candidate_source,
        count(*)                                        as applications,
        count(*) filter (where reached_recruiter_screen) as recruiter_screens,
        count(*) filter (where reached_technical_screen) as technical_screens,
        count(*) filter (where reached_onsite)           as onsites,
        count(*) filter (where received_offer)           as offers,
        count(*) filter (where accepted_offer)           as hires
    from {{ ref('fct_applications') }}
    group by 1, 2
)
select
    applied_quarter,
    candidate_source,
    applications,
    applications < {{ var('min_group_size') }}                                  as is_suppressed,
    {{ suppress('recruiter_screens', 'applications') }}                         as recruiter_screens,
    {{ suppress('technical_screens', 'applications') }}                         as technical_screens,
    {{ suppress('onsites', 'applications') }}                                   as onsites,
    {{ suppress('offers', 'applications') }}                                    as offers,
    {{ suppress('hires', 'applications') }}                                     as hires,
    {{ suppress('round(100.0 * hires / applications, 2)', 'applications') }}    as app_to_hire_pct,
    {{ suppress('round(100.0 * hires / nullif(offers, 0), 1)', 'applications') }} as offer_accept_pct
from base
