SHELL = /bin/sh
HOLMAKE ?= Holmake

.PHONY: check
check:
	@set -eu; d=$$(mktemp -d); trap 'rm -rf "$$d"' EXIT; \
	cp ../foundations/*Script.sml ../preservation/*Script.sml behaviorScript.sml "$$d"; \
	cd "$$d"; "$(HOLMAKE)" -j1 behaviorTheory.uo
