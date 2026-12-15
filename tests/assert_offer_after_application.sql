select application_id, applied_at, offer_extended_at
from {{ ref('fct_applications') }}
where offer_extended_at < applied_at
