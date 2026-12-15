"""
Generate synthetic ATS + HRIS data and load it into the DuckDB `raw` schema.

Everything here is FAKE (Faker + a fixed seed). No real people data is ever used.
It simulates a realistic recruiting funnel:
    requisitions -> applications -> interviews -> offers -> new hires (employees)

Usage:
    python scripts/generate_data.py [--employees 1500] [--candidates 6000]
"""

import argparse
import random
from datetime import date, datetime, timedelta
from pathlib import Path

import duckdb
from faker import Faker

SEED = 42
DB_PATH = Path(__file__).resolve().parents[1] / "data" / "warehouse.duckdb"

DEPARTMENTS = {
    "Engineering": ["Software Engineer", "Data Engineer", "SRE", "Security Engineer"],
    "Research": ["Research Scientist", "Research Engineer"],
    "Product": ["Product Manager", "Technical Program Manager"],
    "Design": ["Product Designer", "UX Researcher"],
    "People": ["Recruiter", "People Partner", "People Ops Specialist"],
    "Go-To-Market": ["Account Executive", "Solutions Engineer", "Marketing Manager"],
}
LEVELS = {"L3": 140_000, "L4": 175_000, "L5": 215_000, "L6": 265_000, "L7": 330_000}
LOCATIONS = ["San Francisco", "New York", "Seattle", "Remote - US", "London"]
SOURCES = {  # source -> relative volume, pass-rate multiplier
    "Inbound": (0.45, 0.7),
    "LinkedIn": (0.20, 1.0),
    "Sourced": (0.15, 1.2),
    "Referral": (0.15, 1.5),
    "Agency": (0.05, 1.1),
}
STAGES = ["Recruiter Screen", "Technical Screen", "Onsite", "Offer"]
BASE_PASS = {"Recruiter Screen": 0.45, "Technical Screen": 0.50, "Onsite": 0.45}
TERM_REASONS = ["Voluntary - New Opportunity", "Voluntary - Relocation",
                "Voluntary - Personal", "Involuntary - Performance", "Involuntary - Restructure"]

TODAY = date(2026, 12, 1)
START = date(2022, 1, 1)


def rand_date(fake, start, end):
    return fake.date_between_dates(date_start=start, date_end=end)


def build(n_employees: int, n_candidates: int):
    random.seed(SEED)
    fake = Faker()
    Faker.seed(SEED)

    # ---------- Existing employees (HRIS) ----------
    employees = []
    for i in range(1, n_employees + 1):
        dept = random.choice(list(DEPARTMENTS))
        level = random.choices(list(LEVELS), weights=[25, 30, 25, 14, 6])[0]
        first, last = fake.first_name(), fake.last_name()
        hire = rand_date(fake, START, TODAY - timedelta(days=30))
        term, reason = None, None
        if random.random() < 0.40:
            term = hire + timedelta(days=random.randint(90, 1400))
            if term >= TODAY:
                term = None
            else:
                reason = random.choice(TERM_REASONS)
        employees.append({
            "employee_id": f"E{i:05d}",
            "candidate_id": None,
            "first_name": first,
            "last_name": last,
            "work_email": f"{first}.{last}{i}@example-corp.com".lower(),
            "personal_phone": fake.phone_number(),
            "home_address": fake.address().replace("\n", ", "),
            "date_of_birth": rand_date(fake, date(1965, 1, 1), date(2002, 1, 1)),
            "department": dept,
            "job_title": random.choice(DEPARTMENTS[dept]),
            "job_level": level,
            "location": random.choice(LOCATIONS),
            "manager_id": None,
            "hire_date": hire,
            "termination_date": term,
            "termination_reason": reason,
            "base_salary": round(LEVELS[level] * random.uniform(0.85, 1.2), -3),
            "updated_at": datetime.combine(TODAY, datetime.min.time()),
        })
    # simple management chain: managers are L6+/same dept
    by_dept = {}
    for e in employees:
        by_dept.setdefault(e["department"], []).append(e)
    for dept, rows in by_dept.items():
        managers = [r for r in rows if r["job_level"] in ("L6", "L7")] or rows[:1]
        for r in rows:
            m = random.choice(managers)
            if m["employee_id"] != r["employee_id"]:
                r["manager_id"] = m["employee_id"]

    interviewer_pool = [e["employee_id"] for e in employees if e["termination_date"] is None]

    # ---------- Requisitions ----------
    reqs = []
    for i in range(1, 301):
        dept = random.choice(list(DEPARTMENTS))
        opened = rand_date(fake, START, TODAY - timedelta(days=20))
        reqs.append({
            "requisition_id": f"R{i:04d}",
            "department": dept,
            "job_title": random.choice(DEPARTMENTS[dept]),
            "job_level": random.choices(list(LEVELS), weights=[20, 30, 28, 15, 7])[0],
            "location": random.choice(LOCATIONS),
            "opened_at": opened,
            "status": "Open",
            "closed_at": None,
        })

    # ---------- Candidates, applications, interviews, offers ----------
    candidates, applications, interviews, offers, new_hires = [], [], [], [], []
    src_names = list(SOURCES)
    src_weights = [SOURCES[s][0] for s in src_names]
    emp_seq = n_employees
    int_seq = off_seq = 0

    for c in range(1, n_candidates + 1):
        first, last = fake.first_name(), fake.last_name()
        source = random.choices(src_names, weights=src_weights)[0]
        req = random.choice(reqs)
        applied = req["opened_at"] + timedelta(days=random.randint(0, 90))
        if applied >= TODAY:
            applied = TODAY - timedelta(days=random.randint(1, 10))
        cand_id = f"C{c:06d}"
        candidates.append({
            "candidate_id": cand_id,
            "first_name": first,
            "last_name": last,
            "email": fake.unique.email(),
            "phone": fake.phone_number(),
            "linkedin_url": f"https://linkedin.com/in/{first.lower()}-{last.lower()}-{c}",
            "source": source,
            "created_at": applied,
        })
        app_id = f"A{c:06d}"
        app = {
            "application_id": app_id,
            "candidate_id": cand_id,
            "requisition_id": req["requisition_id"],
            "applied_at": applied,
            "current_stage": "Application Review",
            "status": "Active",
            "rejected_at": None,
            "rejection_reason": None,
        }
        t = applied
        mult = SOURCES[source][1]
        for stage in STAGES:
            t = t + timedelta(days=random.randint(3, 14))
            if t >= TODAY:  # still in-flight
                break
            app["current_stage"] = stage
            if stage == "Offer":
                off_seq += 1
                accepted = random.random() < 0.78
                responded = t + timedelta(days=random.randint(1, 7))
                start = responded + timedelta(days=random.randint(14, 45))
                salary = round(LEVELS[req["job_level"]] * random.uniform(0.9, 1.15), -3)
                offers.append({
                    "offer_id": f"O{off_seq:05d}",
                    "application_id": app_id,
                    "extended_at": t,
                    "responded_at": responded,
                    "status": "Accepted" if accepted else "Declined",
                    "base_salary": salary,
                    "sign_on_bonus": random.choice([0, 0, 10_000, 25_000, 50_000]),
                    "start_date": start if accepted else None,
                })
                if accepted:
                    app["status"] = "Hired"
                    req["status"], req["closed_at"] = "Filled", responded
                    if start < TODAY:
                        emp_seq += 1
                        new_hires.append({
                            "employee_id": f"E{emp_seq:05d}",
                            "candidate_id": cand_id,
                            "first_name": first,
                            "last_name": last,
                            "work_email": f"{first}.{last}{emp_seq}@example-corp.com".lower(),
                            "personal_phone": fake.phone_number(),
                            "home_address": fake.address().replace("\n", ", "),
                            "date_of_birth": rand_date(fake, date(1965, 1, 1), date(2002, 1, 1)),
                            "department": req["department"],
                            "job_title": req["job_title"],
                            "job_level": req["job_level"],
                            "location": req["location"],
                            "manager_id": random.choice(interviewer_pool),
                            "hire_date": start,
                            "termination_date": None,
                            "termination_reason": None,
                            "base_salary": salary,
                            "updated_at": datetime.combine(TODAY, datetime.min.time()),
                        })
                else:
                    app["status"], app["rejected_at"] = "Rejected", responded
                    app["rejection_reason"] = "Offer Declined"
                break
            int_seq += 1
            passed = random.random() < min(BASE_PASS[stage] * mult, 0.95)
            score = random.choice([3, 4]) if passed else random.choices([1, 2, 3], weights=[35, 50, 15])[0]
            interviews.append({
                "interview_id": f"I{int_seq:06d}",
                "application_id": app_id,
                "stage": stage,
                "scheduled_at": datetime.combine(t, datetime.min.time()) + timedelta(hours=random.randint(9, 17)),
                "interviewer_employee_id": random.choice(interviewer_pool),
                "score": score,
                # free text often contains PII / sensitive notes -> must never reach marts
                "feedback_notes": fake.sentence(nb_words=14) + f" Candidate {first} mentioned {fake.city()}.",
            })
            if not passed:
                app["status"], app["rejected_at"] = "Rejected", t
                app["rejection_reason"] = f"Not selected at {stage}"
                break
        applications.append(app)

    return {
        "employees": employees + new_hires,
        "requisitions": reqs,
        "candidates": candidates,
        "applications": applications,
        "interviews": interviews,
        "offers": offers,
    }


def load(tables: dict):
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    con = duckdb.connect(str(DB_PATH))
    con.execute("create schema if not exists raw")
    for name, rows in tables.items():
        cols = list(rows[0].keys())
        con.execute(f"drop table if exists raw.{name}")
        # build via a temporary Python list -> DuckDB relation
        import pandas as pd  # local import keeps the dependency obvious
        df = pd.DataFrame(rows, columns=cols)
        con.register("tmp_df", df)
        con.execute(f"create table raw.{name} as select *, current_timestamp as _loaded_at from tmp_df")
        con.unregister("tmp_df")
        print(f"  raw.{name:<13} {len(rows):>7,} rows")
    con.close()


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--employees", type=int, default=1500)
    p.add_argument("--candidates", type=int, default=6000)
    a = p.parse_args()
    print(f"Generating synthetic people data -> {DB_PATH}")
    load(build(a.employees, a.candidates))
