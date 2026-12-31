# What Can a Shen Program See?

[Read the seven-page paper](paper.pdf) · [Edit the Typst source](paper.typ) · [Use strict extraction](../verification/strict.md) · [Inspect proof obligations](../verification/ledger.md)

Counting names, inspecting arity and invoking a function require different
parts of a Shen image. The examples below preserve the failed extractions
as well as the repaired ones. All runs use trusted source.

## Evidence register · 30 December 2026

| Record | Contents and scope |
|---|---|
| [Originals](original/SHA256SUMS) | Supplied Linux review, replay ZIP and beta patch, copied unchanged. The earlier 43.9 paper supplies historical JIT 0.23 timings and registration interventions. |
| [Source snapshot](original/tree.tar.gz) | The local working tree at d843bbf plus unpublished changes, restricted to the [audit manifest](original/source-audit.sha256). All 467 files match, including verification/study.pdf, the only file missing from the reported Linux reconstruction. The [local digest](original/local.sha256) covers tree.local.tar.gz with all 467. The portable tree.tar.gz omits only the seven .claude/tracking files. Use the archive digest as identity. HEAD alone is insufficient. |
| [Linux study](original/Yggdrasil-yg2-review.md) | Debian 13 x86-64, JIT 0.24. Inside the ZIP see observations/environment.json, lexical.json, lexical-launch.json, timing-check.json and the failure logs. The new macOS work does not remeasure Linux timings. |
| [Before](mac/before/) and [after](mac/after/) | Darwin arm64 JIT 0.24. Each directory contains the original thirteen ordinary pairs, six selected strict pairs, six added pairs and their stock and strict diagnostics. Both link policies are kept. All seven before JSON files match the Linux ZIP exactly. No earlier evidence has been regenerated in place. |
| [Procedure](mac/escape-stock.txt) and [data reader](mac/reader.txt) | Stock returns a procedure. The strict escape changed from acceptance to refusal. The data-only observer remains refused. Neither counts toward paired runs. |
| [Service controls](mac/services.json) | Held out from both cohorts. Arithmetic, lists, dictionary and byte input print ok on stock and both ordinary images. Only arithmetic passes strict admission. |
| [Proof replay](mac/hol.log) | Fresh K14 build, including recursive_example and replay_preserves_observations. The original stack theorem remains in the snapshot. See mac/beta-before.log and mac/beta-after.log for the two closed projections. |
| [Current manifest](current.sha256) | Source, proof, paper and measurement hashes for this local revision. The historical manifest remains unchanged. |

Counts per policy are matching successes / matching failures / differences.

| Study | Early optimizer | Table repair at audit | Current |
|---|---|---|---|
| Ordinary 13 | 6 / 3 / 4 | 9 / 3 / 1 | 10 / 3 / 0 |
| Added 6 | — | 1 / 2 / 3 | 4 / 2 / 0 |
| Selected strict 6 | — | 6 / 0 / 0 | 6 / 0 / 0 |

The strict admission scan refuses 7/13 original programs and 6/6 added
programs. Its scope.txt also lists symbolic substitution and the escape.
The matched failures remain failures. Unknown fn and arity targets cost the
entire kernel. Graph ablations are diagnostic calculations only.

## Reproduction

Run at the project root with Go 1.27, Python 3.10+, jq, curl, make, a C
compiler and Shen/JIT 0.24. Use Typst 0.15.1 and the same fonts for PDF
byte comparison. The native tests need no HOL installation. Use K14 for the
independent model and bundle checks. Put Soufflé 2.5 on PATH for all 27
oracle comparisons. No command publishes anything.

```sh
export YGGDRASIL_HOST=/absolute/path/to/shen-jit
shasum -a 256 -c research/current.sha256
make research-check
go test -count=1 -timeout 10m ./...
make model-audit hol4-audit HOLMAKE=/absolute/path/to/Holmake
work=$(mktemp -d)
typst compile --creation-timestamp 1798675200 research/paper.typ "$work/paper.pdf"
cmp research/paper.pdf "$work/paper.pdf"
sh .github/build-shen-jit.sh "$work/jit" 0.24
sh research/replay.sh "$work/replay" "$work/jit"
python3 -B research/services.py "$work/replay/after/yg" "$work/jit" "$work/services"
cmp research/mac/services.json "$work/services/services.json"
```

The replay builds from the historical tarball and current working sources
separately. Keep the builder disposable. On a different host, investigate
a byte comparison failure using the observation fields in check.py. The
archived REPLAY.md also covers Linux lexical reconstruction. The original
graph timing paper used different inputs and timing boundaries from the
launch series in verification/replay/launches.json.

For the macOS arm64 release comparison use the separately pinned 0.16
distribution, including its library scripts. The embedded Go CLI exercises
43.9 independently. The alias and election comparisons use matching 43.7.

```sh
sh scripts/posix-tools.sh "$work/tools" macos-arm64
VERIFY_POSIX=1 COMPOSE="$work/tools/compose/shen-compose" \
  YGGDRASIL_HOST="$work/tools/jit/shen-jit" sh scripts/verify-image.sh
```

The local run passed 65 top-level Go tests and 97 subtests with no skips,
both release profiles, the bundle audit and model replay. These are finite
observations. No port is qualified for arbitrary applications. The proof
programme still needs a decoding and refinement argument and independent
technical review before a verified-extraction paper.
