select
    candidate_id,
    trim(first_name)          as first_name,
    trim(last_name)           as last_name,
    lower(trim(email))        as email,
    phone,
    linkedin_url,
    source                    as candidate_source,
    cast(created_at as date)  as created_at
from {{ source('raw', 'candidates') }}
