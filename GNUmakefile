# The original Makefile remains byte-pinned by research/current.sha256.
include Makefile

.PHONY: preservation-native preservation-audit preservation-mutations \
 preservation-applications preservation-refinement preservation-clean \
 preservation-benchmarks preservation-paper preservation-qualification \
 preservation-replay

preservation-native:
	$(MAKE) -C verification/preservation native
	python3 -B verification/ordered/check.py

preservation-audit:
	$(MAKE) -C verification/preservation audit
	$(MAKE) -C verification/decoding check
	$(MAKE) -C verification/certificates audit
	$(MAKE) -C verification/heap check
	$(MAKE) -C verification/registrations check
	$(MAKE) -C verification/behavior check
	python3 -B verification/mutations/actual.py --audit

preservation-mutations:
	$(MAKE) -C verification/mutations check actual

preservation-applications:
	$(MAKE) -C verification/dispatch check real-check
	$(MAKE) -C verification/applications check live-test

preservation-refinement:
	python3 -B verification/qualification/gates.py --refinement

preservation-clean:
	python3 -B verification/qualification/clean.py

preservation-benchmarks:
	$(MAKE) -C verification/applications benchmark

preservation-paper:
	@set -eu; d=$$(mktemp -d); trap 'rm -rf "$$d"' EXIT; \
	typst compile --creation-timestamp 1798675200 verification/qualification/paper.typ "$$d/paper.pdf"; \
	cmp "$$d/paper.pdf" verification/qualification/paper.pdf

preservation-replay: preservation-native preservation-audit preservation-mutations preservation-applications preservation-paper
	python3 -B verification/foundations/clean.py
	$(MAKE) research-check
	go test -count=1 -timeout 10m ./...

preservation-qualification: preservation-clean
	python3 -B verification/qualification/gates.py
