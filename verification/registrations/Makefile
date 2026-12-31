SHELL = /bin/sh
HOLMAKE ?= Holmake

.PHONY: audit check

audit:
	@set -eu; d=$$(mktemp -d); trap 'rm -rf "$$d"' EXIT; \
	  cp ../foundations/metadataScript.sml ../foundations/signaturesScript.sml registrationsScript.sml "$$d"; \
	  cd "$$d"; "$(HOLMAKE)" -j1 registrationsTheory.uo

check: audit
