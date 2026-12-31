PYTHON ?= python3
.PHONY: check benchmark live-test
check:
	$(PYTHON) -B compare.py ../../evidence/jit024/strict/results.json
	$(PYTHON) -B -m unittest test_compare

benchmark:
	$(PYTHON) -B live_benchmark.py

live-test:
	$(PYTHON) -B live_benchmark.py --repeats 2 >/dev/null
