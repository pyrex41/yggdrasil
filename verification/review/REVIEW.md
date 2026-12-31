# Independent review of the empirical paper

This review was generated from the frozen JSON files under `research/mac/`,
without reading classifications from the paper. Run `python3
verification/review/reconstruct.py` to reproduce the counts.

## Reconstructed outcomes

| cohort | table repair at audit | current state |
|---|---:|---:|
| ordinary original, 13 pairs | 9 successes / 3 failures / 1 difference | 10 successes / 3 failures / 0 differences |
| added probe, 6 pairs | 1 success / 2 failures / 3 differences | 4 successes / 2 failures / 0 differences |
| selected strict, 6 pairs | 6 successes / 0 failures / 0 differences | 6 successes / 0 failures / 0 differences |

The raw ordinary JSON contains 13 cases and 26 records. The raw strict JSON
contains six cases and 12 records. The additional `paired.json` and `fixed.json`
files each contain six cases and 12 records. Every full/slice pair has equal
user and stdin hashes. The audited ordinary discrepancy is `computed-call`.
The three audited added discrepancies are `reflected`, `published` and `arity`.
The current files show no remaining full/slice stream discrepancy in either
cohort. The current ordinary failures are `branch`, `forced-read` and
`helper-read`, and they fail on both sides.

The strict admission scan is a separate measurement. It refuses seven of the
13 original programs and all six added probes. Its six selected strict image
pairs have equal exit status, streams and user hashes. These counts should not
be combined with ordinary execution counts.

## Six-question trace

The manuscript answers the six questions across sections rather than presenting
an explicit numbered table. The trace below is the reviewer's reconstruction.

| question | paper location | disposition |
|---|---|---|
| assignment-order complexity | “The initialization problem” | Conceptual answer and a restricted literal-write model. Executable refinement remains open. |
| correctness proof | “The pure case” and “Correctness and its limits” | Restricted lookup and boot models are proved. End-to-end KLambda preservation remains open. |
| port-specific boilerplate | “The port boundary” | Host obligations and case convention are described. Common Lisp qualification is explicitly open. |
| runtime macros | “Reflection” and “A disappearing namespace” | Registry observations and strict refusal are measured. Higher-order and evaluator behavior remain bounded by the stated contract. |
| when to give up | “Reflection”, Appendix A and strict manual | Refusal conditions are documented for unresolved dynamic targets, weak initialization evidence and unsupported syntax. |
| documentation, timing, complexity and Warshall | “Experimental results”, Appendix A and Appendix C | Measurements and reproduction commands are present. Historical graph timing and current executable timing use different experiments and are labeled separately. |

## Claims needing editorial attention

* The phrase “answers all six questions” should be accompanied by an explicit
  six-row table in the paper. The section trace above is an audit aid, not a
  substitute for that table.
* “Four original result files” refers to ordinary and strict `results.json`
  and `fixed-results.json`. State that mapping directly because the evidence
  register also contains the three added JSON files.
* The paper's “strict executable sample” is the six-case strict cohort. It
  should name those six cases or link to `strict-results.json`.
* “Refused seven of the original thirteen” is an admission-scan count, not an
  execution failure rate. Keep that distinction in the results table.
* The current ordinary cohort has no stream differences, although it retains
  three matching failures. The paper should say “10 matching successes, 3
  matching failures, 0 differences” wherever it summarizes the final cohort.
* The 50% reduction target and all T01–T18 obligations remain open. The paper
  states this, and the review found no evidence that would justify changing
  that status.

No claim in this review upgrades a measured or checked result to proved.

## Fresh replay and corrections · 30 December 2026

The independent reviewer reconstructed the cohort results and question
mapping above. The following checks by the implementing agent extend that
review. The frozen manuscript and archive remain unchanged. No external
peer review is implied.

The [reconstruction output](tables.txt) separates three checkpoints. The
table above starts at the audit checkpoint. “Early” in its first column
means **after the table repair**. The original pre-repair ordinary files
under evidence/jit024 give 6 matching successes, 3 matching failures and
4 differences. The table repair removes the three observer differences.
The subsequent repair removes the computed-call difference. On each link
policy the final outcome is 10/3/0 for the original thirteen and 4/2/0 for
the added six. The two remaining added failures, shallow and deep, both
read an unset global. Together with branch, forced-read and helper-read
they explain all five matching failures. None is counted as a success.

The four original comparison records are ordinary-results.json,
ordinary-fixed-results.json, strict-results.json and strict-fixed-results.json.
Their 76 records count both sides and both policies. The selected strict
six comprise fib, hello, symbolic, exports-only, macro-only and tables.
The admission scan instead includes dormant among the original thirteen
and treats symbolic separately. The strict six therefore do not represent
all strict requests. The escape was checked before and refused afterward.
All six added probes were refused without publishing a bundle. The four
held-out controls each printed ok on stock and both ordinary sides with
manifest-selected support. Only arithmetic passed strict admission. No
forced-policy service replay is claimed.

### Reproduction record

On macOS 27.3.1 arm64 with Go 1.27.0, Python 3.15.2 and Typst 0.15.1,
the extracted package passed all 507 file digests. The rebuilt seven-page
PDF matched exactly. A new upstream 0.24 builder and native 43.9 host
completed research/replay.sh. All fourteen JSON comparisons, both
projection checks and both admission scans passed. A fresh services.py
run matched services.json. Separate bare and VERIFY_POSIX=1 invocations
of scripts/verify-image.sh passed using shen-compose 0.4.0 and JIT 0.16
on 43.7 with the independent embedded 43.9 checks.

| Artifact | SHA-256 |
|---|---|
| research/reproduction.tar.gz | 04d10410102aeb363b588776dc7c5d63d79ca84dd0d9ab7450e2d3d6a0c86cf4 |
| Rebuilt paper.pdf | 382a78992dfa45ca8213102b2f615e5fc88767931051c29d0173e12e26bcde34 |

To repeat, extract the archive in a fresh directory and follow the
[replay instructions](../../research/README.md) there. Run the bare
release command once with VERIFY_POSIX=0 and again with 1. From the
package root, after replay, use the same shell variable work as the guide.

```sh
audit="$work/replay/Yggdrasil-yg2-replay"
fib="$work/replay/after/ordinary/inputs/fib"
python3 -B "$audit/lexical.py" . "$fib/full" "$fib/slice" >"$work/graph.json"
cmp "$work/graph.json" "$audit/observations/lexical.json"
```

### What the evidence supports

The recomputed graph JSON matched byte for byte. Changing boot moved the
calculation across 50%. The two ordinary-boot graph rows have no execution
or preservation evidence. The Linux lexical launch data refer to the
full-boot candidate only. Their sizes were reconstructed from recorded
runs, without running Linux binaries on macOS. Reaggregating 2,280 stored
launches reproduces 41 executable hashes, and variation within a single
hash exceeds the reported median difference. A speedup claim would be
unsupported. The separate supplied Yggdrasil-43.9-study.zip
(SHA-256 5d608c27a1d7807ee6fc0ede3d703f9efebf17519e02464e069da2755a21f14f)
passed all 229 recorded digests and its offline check.py. Raw copies of
experiment/samples.csv and jit/ablation.json here reproduce the JIT 0.23
medians and isolated substitutions. All 96 stored graph comparisons agreed.
The export-only change gave false 79, the macro-only change true 278,
both true 79 and neither false 278. This is reanalysis of historical
observations. No new JIT 0.23 timing run was made. Common Lisp qualification, general reflection safety and
end-to-end extraction correctness remain open.
