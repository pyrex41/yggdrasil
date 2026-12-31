YGGDRASIL_HOST ?= shen-jit
HOLMAKE ?= Holmake

.PHONY: native audit decode check experiment
native:
	"$(YGGDRASIL_HOST)" eval -l recursive.shen -e '(load "tests.shen")'
	"$(YGGDRASIL_HOST)" eval -l rows.shen -e '(load "rows-tests.shen")'
	"$(YGGDRASIL_HOST)" eval -l bytes.shen -e '(do (load "rows.shen") (load "from-bytes.shen") (load "from-tests.shen"))'

decode:
	python3 -B -m unittest snapshot_test
	YGGDRASIL_HOST="$(YGGDRASIL_HOST)" python3 -B replay.py

audit:
	@set -eu; work=$$(mktemp -d); trap 'rm -rf "$$work"' EXIT; \
	cp ../hol4/*Script.sml *Script.sml "$$work"; \
	cd "$$work"; "$(HOLMAKE)" -j1 formatTheory.uo metadataTheory.uo orderedTheory.uo

check: native audit
	python3 -B -m unittest snapshot_test
	HOLMAKE="$(HOLMAKE)" YGGDRASIL_HOST="$(YGGDRASIL_HOST)" python3 -B replay.py --audit-deletion

experiment:
	@test -n "$(PREPARED_JIT_024)"
	YGGDRASIL_HOST="$(YGGDRASIL_HOST)" python3 -Bu replay.py --images "$(PREPARED_JIT_024)" --experiment
