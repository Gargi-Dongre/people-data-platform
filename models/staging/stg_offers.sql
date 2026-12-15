select
    offer_id,
    application_id,
    cast(extended_at as date)          as extended_at,
    cast(responded_at as date)         as responded_at,
    status                             as offer_status,
    cast(base_salary as decimal(12,2)) as base_salary,
    cast(sign_on_bonus as decimal(12,2)) as sign_on_bonus,
    cast(start_date as date)           as start_date
from {{ source('raw', 'offers') }}
