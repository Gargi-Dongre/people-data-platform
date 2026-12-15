-- Offer-level compensation for Total Rewards / offer approvals.
select
    o.offer_id,
    a.application_id,
    c.candidate_id,
    c.first_name,
    c.last_name,
    r.department,
    r.job_level,
    o.extended_at,
    o.offer_status,
    o.base_salary,
    o.sign_on_bonus,
    o.start_date
from {{ ref('stg_offers') }} o
join {{ ref('stg_applications') }} a using (application_id)
join {{ ref('stg_candidates') }} c using (candidate_id)
join {{ ref('stg_requisitions') }} r using (requisition_id)
