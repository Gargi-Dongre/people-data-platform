select
    requisition_id,
    department,
    job_title,
    job_level,
    location,
    cast(opened_at as date)  as opened_at,
    cast(closed_at as date)  as closed_at,
    status                   as requisition_status
from {{ source('raw', 'requisitions') }}
