SHELL = /bin/sh
HOLMAKE ?= Holmake

.PHONY: check
check:
	@set -eu; d=$$(mktemp -d); trap 'rm -rf "$$d"' EXIT; \
	cp ../foundations/*Script.sml ../preservation/*Script.sml heapScript.sml "$$d"; \
	cd "$$d"; "$(HOLMAKE)" -j1 heapTheory.uo
