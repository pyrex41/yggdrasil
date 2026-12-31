SHELL := /bin/sh
PYTHON ?= python3

.PHONY: check report actual

check:
	$(PYTHON) -B run.py

report:
	MUTATION_REPORT=mutation-report.json $(PYTHON) -B run.py

actual:
	$(PYTHON) -B actual.py --mutations
