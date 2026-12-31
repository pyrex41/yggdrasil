HOLMAKE ?= Holmake
.PHONY: check

check:
	@set -eu; d=$$(mktemp -d); trap 'rm -rf "$$d"' EXIT; \
	 cp ../foundations/bytesScript.sml decoderScript.sml "$$d"; cd "$$d"; "$(HOLMAKE)" -j1 decoderTheory.uo

