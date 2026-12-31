SHELL = /bin/sh
HOLMAKE ?= Holmake
.PHONY: check audit native paper
check: audit native

audit:
	@set -eu; d=$$(mktemp -d); trap 'rm -rf "$$d"' EXIT; \
	cp ../hol4/*Script.sml ../foundations/*Script.sml *Script.sml "$$d"; \
	cd "$$d"; "$(HOLMAKE)" -j1 machineTheory.uo instancesTheory.uo

native:
	@set -eu; out=$$(mktemp); trap 'rm -f "$$out"' EXIT; \
	python3 -B replay.py >"$$out"; cmp ledger.json "$$out"

paper:
	typst compile --creation-timestamp 1798675200 paper.typ paper.pdf
