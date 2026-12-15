"""
Show what the platform produces, and how the SAME person looks from each access tier.

    python scripts/demo.py
"""

from pathlib import Path

import duckdb

DB = Path(__file__).resolve().parents[1] / "data" / "warehouse.duckdb"
con = duckdb.connect(str(DB), read_only=True)


def section(title):
    print(f"\n{'=' * 78}\n{title}\n{'=' * 78}")


emp_id, emp_key = con.sql("""
    select employee_id, employee_key from hr_restricted.dim_employees_restricted
    where candidate_id is not null and is_active order by employee_id limit 1
""").fetchall()[0]

section("1. Same employee, three access tiers")
print("\n[HR_ADMIN]  hr_restricted.dim_employees_restricted  (full PII + comp)")
print(con.sql(f"""select employee_id, first_name, last_name, work_email, date_of_birth,
                         department, job_level, base_salary
                  from hr_restricted.dim_employees_restricted where employee_id = '{emp_id}'"""))
print("[ANALYST]  core.dim_employees  (pseudonymized key, month-level dates, no comp)")
print(con.sql(f"""select employee_key, department, job_level, location, hire_month, is_active, tenure_days
                  from core.dim_employees where employee_key = '{emp_key}'"""))

section("2. Recruiter view: names visible, contact masked, no comp / feedback")
print(con.sql("""select candidate_display_name, candidate_email_masked, candidate_phone_masked,
                        job_title, current_stage, days_in_process
                 from recruiting.rpt_candidate_pipeline order by days_in_process limit 5"""))

section("3. Hiring funnel by source (last 4 full quarters)")
print(con.sql("""
    select candidate_source,
           sum(applications) as applications, sum(onsites) as onsites,
           sum(offers) as offers, sum(hires) as hires,
           round(100.0 * sum(hires) / sum(applications), 1) as app_to_hire_pct
    from analytics.agg_hiring_funnel
    where applied_quarter >= (select max(applied_quarter) - interval 12 month from analytics.agg_hiring_funnel)
      and applied_quarter <  (select max(applied_quarter) from analytics.agg_hiring_funnel)
    group by 1 order by app_to_hire_pct desc
"""))

section("4. k-anonymity in action: small cells are suppressed, not exposed")
print(con.sql("""select department, hire_quarter, hires, is_suppressed, median_days_to_hire
                 from analytics.agg_time_to_hire
                 order by is_suppressed desc, hire_quarter desc limit 6"""))

section("5. Annualized attrition by department (latest quarter)")
print(con.sql("""select department, quarter_start, avg_headcount, terminations,
                        voluntary_terminations, annualized_attrition_pct
                 from analytics.agg_attrition
                 where quarter_start = (select max(quarter_start) from analytics.agg_attrition)
                 order by annualized_attrition_pct desc"""))
