YGGDRASIL_HOST ?= shen-jit
export YGGDRASIL_HOST
HOLMAKE ?= Holmake

.PHONY: baseline counterexamples checker-test hol4-prove
baseline:
	sh scripts/smoke-jit-024.sh "$(shell command -v "$(YGGDRASIL_HOST)")"
	go test -count=1 -timeout 10m ./...

counterexamples:
	python3 experiments/observers/run.py

checker-test: strict-checker-image
	"$(YGGDRASIL_HOST)" eval -l checker/direct.shen -e '(load "checker/mutations.shen")'

hol4-prove:
	@set -eu; work=$$(mktemp -d); trap 'rm -rf "$$work"' EXIT; \
	cp verification/hol4/*Script.sml "$$work"; \
	cd "$$work"; "$(HOLMAKE)" -j1 validationTheory.uo

.PHONY: strict-checker-image hol4-audit
strict-checker-image:
	@set -eu; work=$$(mktemp -d); trap 'rm -rf "$$work"' EXIT; \
	cp checker/strict.shen "$$work"; \
	(cd "$$work"; "$(shell command -v "$(YGGDRASIL_HOST)")" eval -e '(bootstrap "strict.shen")'); \
	cmp checker/strict.kl "$$work/strict.kl"

hol4-audit: hol4-prove strict-checker-image
	@set -eu; work=$$(mktemp -d); trap 'rm -rf "$$work"' EXIT; \
	go build -o "$$work/yg" .; \
	"$$work/yg" shake --strict tests/fib.shen "$$work/bundle"; \
	HOLMAKE="$(HOLMAKE)" "$$work/yg" verify --hol4 "$$work/bundle"

.PHONY: equality-test closure-test model-audit study-delta study-measure study-paper
equality-test:
	"$(YGGDRASIL_HOST)" eval -l verification/shen/kernel.shen -e '(load "verification/shen/tests.shen")'

closure-test:
	go test -count=1 -timeout 4m -run 'TestClosureStudy|TestDeadComponent' .

model-audit:
	@set -eu; work=$$(mktemp -d); trap 'rm -rf "$$work"' EXIT; \
	cp verification/hol4/*Script.sml "$$work"; \
	cd "$$work"; "$(HOLMAKE)" -j1 stackTheory.uo bootTheory.uo
	YGG_CLOSURE_AUDIT=1 HOLMAKE="$(HOLMAKE)" $(MAKE) closure-test

study-delta:
	@set -eu; work=$$(mktemp -d); trap 'rm -rf "$$work"' EXIT; \
	go build -o "$$work/yg" .; \
	cp tests/fib.shen "$$work/fib.shen"; \
	"$$work/yg" shake --strict "$$work/fib.shen" "$$work/v1"; \
	"$$work/yg" shake "$$work/fib.shen" "$$work/ordinary" --host builtin; \
	python3 verification/delta.py "$$work/v1/full" "$$work/ordinary" >"$$work/fib.json"; \
	cmp verification/replay/fib.json "$$work/fib.json"

study-measure:
	@test -n "$(ORDINARY)" && test -n "$(STRICT)" && test -n "$(OUTPUT)"
	mkdir "$(OUTPUT)"
	python3 verification/measure.py "$(STRICT)" "$(OUTPUT)"
	python3 verification/launches.py "$(ORDINARY)" "$(STRICT)" >"$(OUTPUT)/launches.json"

study-paper:
	typst compile --creation-timestamp 1798675200 verification/study.typ verification/study.pdf

.PHONY: empirical-paper substitution-oracle research-check
empirical-paper:
	typst compile --creation-timestamp 1798675200 research/paper.typ research/paper.pdf

substitution-oracle:
	python3 verification/shen/oracle.py

research-check: equality-test substitution-oracle strict-checker-image
	python3 research/check.py

.PHONY: literal-test
literal-test:
	"$(YGGDRASIL_HOST)" eval -l verification/shen/literal.shen -e '(load "verification/shen/literal-tests.shen")'

research-check: literal-test
