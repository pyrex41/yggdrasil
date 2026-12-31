.PHONY: check
check:
	python3 -B ../mutations/actual.py

HOLMAKE ?= Holmake
.PHONY: audit
audit:
	@set -eu; d=$$(mktemp -d); trap 'rm -rf "$$d"' EXIT; \
	cp ../hol4/*Script.sml ../foundations/*Script.sml ../decoding/decoderScript.sml structuralScript.sml "$$d"; \
	cd "$$d"; "$(HOLMAKE)" -j1 structuralTheory.uo
