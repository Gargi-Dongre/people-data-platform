-- Interview events without free-text feedback (feedback lives only in hr_restricted).
select
    i.interview_id,
    i.application_id,
    i.interview_stage,
    i.scheduled_at,
    {{ pseudonymize('i.interviewer_employee_id') }}  as interviewer_key,
    i.score,
    i.is_positive_score
from {{ ref('stg_interviews') }} i
