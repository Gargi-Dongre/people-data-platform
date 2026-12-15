-- Value-level check: masked emails must never contain a full local part.
select candidate_email_masked
from {{ ref('rpt_candidate_pipeline') }}
where not regexp_matches(candidate_email_masked, '^.\*\*\*@')
