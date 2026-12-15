-- Recruiter working view: active candidates with masked contact info.
-- Recruiters need names to do their job, but not full contact details in a
-- warehouse table, and never compensation or interviewer free-text notes.
select
    a.application_id,
    c.first_name || ' ' || left(c.last_name, 1) || '.'   as candidate_display_name,
    {{ mask_email('c.email') }}                          as candidate_email_masked,
    {{ mask_phone('c.phone') }}                          as candidate_phone_masked,
    c.candidate_source,
    r.requisition_id,
    r.job_title,
    r.department,
    r.job_level,
    a.current_stage,
    a.applied_at,
    date_diff('day', a.applied_at, current_date)         as days_in_process,
    f.interview_count,
    round(f.avg_interview_score, 2)                      as avg_interview_score
from {{ ref('stg_applications') }} a
join {{ ref('stg_candidates') }} c using (candidate_id)
join {{ ref('stg_requisitions') }} r using (requisition_id)
join {{ ref('fct_applications') }} f using (application_id)
where a.application_status = 'Active'
