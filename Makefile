export DBT_PROFILES_DIR := .
PYTHON ?= python3

.PHONY: setup data build test demo all clean

setup:      ## install dependencies
	$(PYTHON) -m pip install -r requirements.txt

data:       ## generate synthetic ATS + HRIS data into DuckDB
	$(PYTHON) scripts/generate_data.py

build:      ## run all models + tests
	dbt build

demo:       ## print the analytics outputs + access matrix
	$(PYTHON) scripts/demo.py

all: data build demo

clean:
	rm -rf target logs data/*.duckdb
