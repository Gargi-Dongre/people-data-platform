select
    application_id,
    candidate_id,
    requisition_id,
    cast(applied_at as date)   as applied_at,
    current_stage,
    status                     as application_status,
    cast(rejected_at as date)  as rejected_at,
    rejection_reason
from {{ source('raw', 'applications') }}
