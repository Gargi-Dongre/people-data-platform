select
    interview_id,
    application_id,
    stage                       as interview_stage,
    scheduled_at,
    interviewer_employee_id,
    score,
    score >= 3                  as is_positive_score,
    feedback_notes              -- free text: never selected beyond hr_restricted
from {{ source('raw', 'interviews') }}
