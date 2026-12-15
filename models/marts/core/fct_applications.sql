-- One row per application with funnel milestones. Candidate identity is pseudonymized;
-- offer compensation is excluded (see hr_restricted.fct_offer_compensation).
with stages as (
    select
        application_id,
        max(case when interview_stage = 'Recruiter Screen' then 1 else 0 end) as reached_recruiter_screen,
        max(case when interview_stage = 'Technical Screen' then 1 else 0 end) as reached_technical_screen,
        max(case when interview_stage = 'Onsite'           then 1 else 0 end) as reached_onsite,
        avg(score)                                                             as avg_interview_score,
        count(*)                                                               as interview_count
    from {{ ref('stg_interviews') }}
    group by 1
)

select
    a.application_id,
    {{ pseudonymize('a.candidate_id') }}                 as candidate_key,
    a.requisition_id,
    r.department,
    r.job_title,
    r.job_level,
    c.candidate_source,
    a.applied_at,
    cast(date_trunc('quarter', a.applied_at) as date)   as applied_quarter,
    a.current_stage,
    a.application_status,
    coalesce(s.reached_recruiter_screen, 0) = 1          as reached_recruiter_screen,
    coalesce(s.reached_technical_screen, 0) = 1          as reached_technical_screen,
    coalesce(s.reached_onsite, 0) = 1                    as reached_onsite,
    o.offer_id is not null                               as received_offer,
    o.offer_status = 'Accepted'                          as accepted_offer,
    s.avg_interview_score,
    coalesce(s.interview_count, 0)                       as interview_count,
    o.extended_at                                        as offer_extended_at,
    case when o.offer_status = 'Accepted' then o.responded_at end as hired_at,
    date_diff('day', a.applied_at, o.extended_at)        as days_to_offer,
    case when o.offer_status = 'Accepted'
         then date_diff('day', a.applied_at, o.responded_at) end as days_to_hire
from {{ ref('stg_applications') }} a
left join {{ ref('stg_requisitions') }} r using (requisition_id)
left join {{ ref('stg_candidates') }}  c using (candidate_id)
left join stages s using (application_id)
left join {{ ref('stg_offers') }} o using (application_id)
