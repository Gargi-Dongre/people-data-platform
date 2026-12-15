# People Data Platform (mini)

A small, **secure-by-default** people data platform: recruiting (ATS) and HR (HRIS) data flow through dbt into tiered marts. Each tier exposes only the data its audience needs.

Everything runs locally in about 10 seconds on DuckDB, with no cloud account needed. All data is **synthetic** (Faker, fixed seed). `snowflake/security.sql` shows how the same tiers are enforced in a production warehouse.

```bash
pip install -r requirements.txt
make all        # generate data -> dbt build (72 models + tests) -> demo output
```

---

## Why this exists

People data is the most sensitive data a company has: compensation, performance, terminations, candidate details. The hard part isn't the pipeline. It's letting analysts, recruiters and leadership **self-serve** without anyone seeing data they shouldn't. Re-identification through small groups ("the only L7 in Design") is part of that risk.

This project treats privacy as a **tested property of the pipeline**. It isn't left as a convention for people to remember.

## Architecture

```mermaid
flowchart LR
    subgraph Sources
        ATS[ATS<br/>candidates · applications<br/>interviews · offers]
        HRIS[HRIS<br/>employees · comp<br/>terminations]
    end
    ATS --> RAW[(raw)]
    HRIS --> RAW
    RAW --> STG[staging<br/>clean + classify every column<br/>meta.pii: direct / sensitive]

    STG --> HR[hr_restricted<br/>full PII + comp<br/>dbt access: private]
    STG --> REC[recruiting<br/>names, masked contact<br/>no comp, no feedback]
    STG --> CORE[core<br/>pseudonymized keys<br/>month-level dates]
    CORE --> AN[analytics<br/>aggregates only<br/>k-anonymity suppressed]
    STG --> AN

    HR -.- R1([HR_ADMIN])
    REC -.- R2([RECRUITING_OPS])
    CORE -.- R3([PEOPLE_ANALYST])
    AN -.- R3
```

| Tier | Who | What they get | What they never get |
|---|---|---|---|
| `hr_restricted` | HR admin / Total Rewards | Full record, comp, offer details, re-link key | — |
| `recruiting` | Recruiters | Candidate names, stage, scores, **masked** email/phone | Comp, interviewer free-text notes |
| `core` | People analysts | Pseudonymized facts/dims, month-level dates | Names, contact, DOB, comp, feedback text |
| `analytics` | Dashboards / leadership | Funnel, time-to-hire, attrition, comp bands | Any cell describing < 5 people |

## Security controls, and how each is enforced

| Control | Implementation | Enforced by |
|---|---|---|
| Column classification | Every PII column tagged `meta.pii: direct \| sensitive` in staging YAML | Docs + maps to Snowflake object tags |
| Pseudonymization | Salted SHA-256 keys (`macros/pii.sql`). Salt comes from env/secrets, never committed | Only `hr_restricted` holds the id ↔ key mapping |
| Masking | `mask_email`, `mask_phone` macros (Snowflake: tag-based dynamic masking policies) | `assert_no_email_values_leak_in_recruiting` test |
| No PII outside restricted tiers | Guardrail test scans `information_schema` for name/email/phone/address/DOB/notes columns in `core` + `analytics` | **Build fails** if anyone adds one |
| No individual comp outside HR | Same pattern for salary/bonus/equity columns in `core` + `recruiting` | **Build fails** |
| Lineage-level access | dbt `groups` + `access: private` on `hr_restricted` models | **dbt refuses to compile** a `ref()` from another group |
| Re-identification | `suppress()` macro nulls metrics for groups under `min_group_size` (default 5) | Custom `k_anonymous` generic test on every analytics model |
| Schema stability | Enforced model contract on `dim_employees` | dbt contract check |
| Data quality | unique / not_null / relationships / accepted_values, plus business rules (termination ≥ hire, offer ≥ application) | `dbt build` in CI |
| Freshness | `loaded_at_field` with warn at 24h / error at 48h | `dbt source freshness` in CI |
| Warehouse RBAC, row-level scoping, audit | `snowflake/security.sql`: roles per tier, HRBP department row-access policy, `ACCESS_HISTORY` audit query | Snowflake |

### Proof that the guardrails work

1. **Leak interviewer feedback into a core model.** In `models/marts/core/fct_interviews.sql`, add `, i.feedback_notes` after `i.is_positive_score`, then run `dbt build`. The result is `FAIL 1 assert_no_direct_pii_outside_restricted`.
2. **Reference restricted HR data from analytics.** Create `models/marts/analytics/leak.sql` containing `select * from {{ ref('dim_employees_restricted') }}`, then run `dbt parse`. dbt refuses: *"not allowed because the referenced node is private to the 'hr' group"*.

Revert both changes afterwards.

## What it produces (`make demo`)

- The **same employee seen from three tiers**: full record for HR, pseudonymized row for analysts.
- The **hiring funnel by source**. In the synthetic data, referrals convert at ~3x the rate of LinkedIn applicants and ~8x inbound.
- **Time-to-hire** by department × quarter, with small cohorts suppressed instead of exposed.
- **Annualized attrition** by department, voluntary vs involuntary.
- **Comp bands** (P25 / median / P75) by department × level, suppressed below 5 people.

## Project layout

```
scripts/generate_data.py     synthetic ATS + HRIS generator (simulated funnel, hires flow into HRIS)
scripts/demo.py              prints the outputs + the access-tier comparison
models/staging/              cleaning + column-level PII classification + source freshness
models/marts/core/           pseudonymized dims/facts (dim_employees has an enforced contract)
models/marts/recruiting/     recruiter pipeline view (masked contact)
models/marts/hr_restricted/  full-fidelity, dbt access: private
models/marts/analytics/      k-anonymous aggregates
macros/                      pii.sql (pseudonymize/mask/suppress), custom generic tests
tests/                       singular guardrail + business-rule tests
snowflake/security.sql       roles, tag-based masking, row access policy, audit query
.github/workflows/ci.yml     generate -> freshness -> build + test on every PR
```

## What I'd add next for production scale

- **Incremental + snapshots:** `dbt snapshot` on employees for SCD2 history (reorgs, level changes), and incremental models for high-volume ATS events.
- **Ingestion:** Fivetran/Airbyte or API extractors for Workday/Greenhouse into a raw zone with immutable, encrypted landing. Orchestrated in Airflow/Dagster with retries and SLAs.
- **Tag propagation:** sync dbt `meta.pii` → Snowflake object tags automatically in a post-hook, so masking follows the column through every downstream model.
- **Access requests as code:** role grants managed in Terraform with an approval workflow, plus periodic access reviews driven by `ACCESS_HISTORY`.
- **Retention & deletion:** candidate data purge jobs for GDPR/CCPA requests and retention windows, with a test that deleted IDs never reappear downstream.
- **Differential privacy** for any externally shared or very fine-grained aggregates, where k-anonymity alone isn't enough.
- **Semantic layer** (dbt metrics / MetricFlow), so "attrition" and "time-to-hire" have one definition across every dashboard and AI tool that queries them.
