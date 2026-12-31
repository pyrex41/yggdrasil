# Yggdrasil review for the next paper draft

30 December 2026 · Shen 43.9 · upstream Shen/JIT 0.24 · Linux x86-64

**Recommendation.** Lead with the observation that listing a name, inspecting its arity and invoking it impose different obligations on an extractor. The first repair preserved what the program could list. A new example shows exactly where that repair stops. The experimental deletion checker supplies a conservative point of comparison.

## Evidence that survived a second platform

The supplied Repomix file includes an older nested repository snapshot. I excluded that snapshot, used the outer sources, recovered line endings and supplied omitted files from the earlier checkout only when they matched the recorded hashes. I matched 466 of 467 entries in `verification/replay/audit.sha256`. The missing entry was the generated `verification/study.pdf`. Its Typst source matched. The original mixed working tree still needs an immutable release revision.

I verified the hashes of both upstream 0.24 archives, built JIT from source, and ran the pinned static host. All 64 top-level Go tests and 97 subtests passed without skips, including 27 Soufflé comparisons. The smoke, observer, checker mutation, equality, Fibonacci delta and lexical closure checks passed on the original snapshot. The extra beta example below exposes a gap in that test suite.

The four JSON result files produced on Linux match the supplied macOS files byte for byte. These are 76 case, side and evaluation-policy combinations. They record status, streams and input hashes. The platform executables differ. Each pair has identical application bytes internally. The ordinary and strict experiments use different frontend routes, so compare their outputs within each pair. For a cross-profile size study generate all candidates from one frozen full export.

| Test family | Original results | Current results | Interpretation |
|---|---|---|---|
| Ordinary, 13 full/slice pairs | 6 matching successes, 3 matching failures, 4 differences | 9 matching successes, 3 matching failures, 1 difference | The three table observers agree. The flagged computed call still fails only after reduction. |
| Conditional setter, forced thunk and helper read | All three labeled checked | All three labeled checked-weak | More accurate warning. All three still fail on both sides. |
| Data reader that also observes exports | Unsafe to assume unchanged metadata | Refused before emission in the new test | Preserves the data-only restriction. |
| Strict deletion-v1 | No comparable baseline | Six selected pairs agree | Same 16 definitions removed in each case. |
| Lexical closure study | Two unbuilt cases in the draft | Two rebuilt pairs agree on Linux | Same 37 deletions and identical kernel bytes. This candidate remains experimental. |

The release workflow has an independent failure. With its pinned tools, the first full TLA election comparison in `scripts/verify-image.sh` line 44 fails at byte 180. The self-hosted image uses 43.7, the Go built-in uses 43.9. In a repeat, running the Go CLI with the same external 43.7 host reproduced the image kernel and both manifests byte for byte. Compare like versions in that job, retain independent 43.9 coverage, and address the later explicit 43.7 built-in alias check. The bare gate failed before any POSIX validation.

## Findings to turn into regressions

### 1. A public name can still be uncallable

`probes/reflected.shen` searches the result of `external shen` for a symbol whose printed name is "sum". It calls that symbol without using `intern` or `string->symbol`. Stock JIT and the full image print 6. The ordinary slice reports an undefined function. The manifest still reports `computed-names=none`.

`probes/published.shen` asks three questions using a string-derived symbol. Is it exported? What is its arity? Does calling it on [1 2 3] return a result? The full program prints `true 1 6`. The ordinary slice prints `true 1 missing`. Both exit successfully because the program catches the exception. Adding one unused definition that mentions `sum` restores its definition and lambda registration, and the expected result returns. The arity-only example separately changes 1 to −1.

Both link policies reproduced all three differences. The strict CLI refused all six additional paired probes and published no candidate. These new probes are outside the original 13. Keep the two denominators separate.

Start at `generated/yggdrasil.shen` lines 486, 571, 1647 and 1890. The observer guard keeps the tables, the name detector looks for specific syntax, and lambda-table entries are still trimmed across modes. Consider three contracts. Enumeration preserves the ordered list. Metadata queries preserve arities and other observed fields. Invocation retains the corresponding callable closures, bodies and dependencies, or causes refusal when the possible targets lack a sound bound. An ordinary warning should identify unresolved dispatch even if a user never directly invokes an interning primitive.

### 2. The initialization diagnostic sees only the nearest helper

In `probes/shallow.shen` a top-level call reads an uninitialized global through one helper. The result is checked-weak. In `probes/deep.shen` a forwarding function introduces one more call. The result returns to checked. Stock, full and reduced programs all fail. This is a limitation of the diagnostic. Propagate potential reads transitively, including recursive groups, through the same kind of fixed point already used for possible writes. Keep guaranteed writes separate. An unknown callee should weaken the diagnostic.

### 3. The experimental Shen equality kernel accepts a false closed equation

Consider the closed term `λx. ((λx_p. λx. x) x)`. Its normal form is the second projection, `λx. λz. z`. The original experimental replayer accepts equality with the first projection, `λx. λz. x`, and rejects the second. Applied to two different values, these projections disagree.

In `verification/shen/kernel.shen`, substitution renames the inner binder to a name that is itself a substitution key. The next substitution then rewrites occurrences that should stay bound. The accompanying patch adds the remaining substitution keys to the names to avoid, tests both projections and updates the local provenance digest. The expanded suite fails on the original and passes on the patched copy. This repairs the demonstrated case. Add generated tests with repeated shadowing and compare against an independent de Bruijn implementation before trusting general substitution.

This is a separate experimental equality replayer. The executable strict path uses the compiled checker from `checker/strict.shen`. The beta defect has no demonstrated effect on strict deletion or HOL4. Applying the patch changes the source snapshot. Keep the historical audit records intact and create a fresh manifest.

### 4. The proof statements need a nonempty application

I read the HOL4 scripts and checked the recorded audit evidence. I did not rerun HOL4 K14 locally. The bundle proof compares ordered definition spans through a trusted adapter and proves lookup agreement conditional on avoiding deleted names. It gives no execution proof for arbitrary Shen. The direct stack and literal boot theories are separate models.

There is a precise issue in `verification/hol4/stackScript.sml`. The theorem `boot_then_app` uses the complement of the finite deletion list as its kept set. The definition of `sealed` requires a row for every kept name. With strings as names, pick a fresh string outside the finite full table and the deletion list. It must have a row, which is impossible. The theorem can be meaningful with a finite name type. Its premise is unsatisfiable for this finite string-keyed application.

Use an explicit set K of retained reachable identifiers. Require K to exclude the deleted names, require the full table to be sealed over K, and place boot and application requests in K. Apply `stack_safe` to get membership in K, then derive avoidance. Include a concrete example with one unused name and a nonempty deletion as a test of applicability. Still derive the relation between real Kλ dispatch and this model. The bundle lookup theorem is independent of the stack issue.

The probe `escape.shen` extracts a procedure from the macro registry and prints it. Stock reports a procedure. The strict CLI accepts the bundle. The proof ledger intends to exclude higher-order observations until modeled. Either restrict these operations to first-order projections or describe how such results are observed. This is a scope discrepancy. No strict execution mismatch was established.

## Why size stops improving

| Fibonacci strategy | Kernel Kλ bytes | Removed | Status |
|---|---:|---:|---|
| Full | 339,680 | 0% | Reference |
| Strict v1 | 336,298 | 1.00% | Reconstructed and checked |
| Lexical closure | 329,861 | 2.89% | Reconstructed, checked syntactically and run in experimental images |
| Ordinary | 19,535 | 94.25% | Executes on this input. Its rewrites still need justification. |

I regenerated the lexical parent maps and hashes for both programs. The initializer alone reaches all 702 retained rows. Both applications introduce the same kernel roots, `pr`, `shen.app` and `stoutput`. They exercise different source algorithms but offer the extractor the same kernel-dependency problem. Keep both as controls, and add a pair whose required kernel services differ after boot.

The new Linux lexical builds reduced Fibonacci from 1,373,492 to 1,356,884 executable bytes and symbolic substitution from 1,373,708 to 1,357,100. Both retained expected output and empty stderr. The adapter used the v1 reduced manifest as a driver input and the study-only kernel in a separate work directory. It did not issue a v1 certificate for these images.

I also varied the initializer and `shen.f-error` definition in a **graph calculation only**. The universe of other definitions remained the full one.

| Initializer | Error handler | Lexically retained rows | Bytes |
|---|---|---:|---:|
| Full | Full | 702 | 329,861 |
| Full | Ordinary | 701 | 329,614 |
| Ordinary | Full | 427 | 164,098 |
| Ordinary | Ordinary | 413 | 160,076 |

These are diagnostic sets. No transformed initializer here has been proved safe. The size difference makes boot and metadata the strongest next research target. Start with one sound transformation, such as deleting a total, effect-free literal assignment overwritten before every possible read. Document the primitive and port assumptions. Then tackle a real registration category and measure how many definitions become removable. Keep the interactive error handler unchanged until the trace contract covers its replacement.

## A submission plan

**The current evidence supports an empirical paper.** Ask where name reachability stops predicting observable behavior in a reflective language. Open with the original two questions, show the repair, and use the advertised-but-uncallable function as the next experiment. Explain the three distinct observations, the fail-closed deletion control and the initializer experiment. Include the prior work, complete commands, negative results and explicit exclusions.

**The stronger verified-extraction claim requires more.** The ledger correctly keeps T01–T18 open for the end-to-end judgment. Define exact bytes and port assumptions, prove avoidance through boot and execution, then connect executable acceptance to that proposition. The proposed v2 milestone requires different application-specific outputs and at least 50% kernel reduction on both designated applications. No v2 result is established here. A useful empirical paper can report that gap honestly.

Before submission, freeze one clean revision, align the image comparison, exercise actual standalone pairs and proof regressions in CI, record refusals for every input, and add held-out applications with distinct dependencies. Reconcile the user manual and older verification pages with the ledger. The prior 0.23 paper should label pre-fix observations historically.

The supplied 2,280 macOS timing samples cover 76 configurations and 41 distinct executable hashes. The same full Fibonacci binary has group medians from 3.639 to 3.829 ms. This spread is larger than the reported 3.829 to 3.664 ms difference. Report elapsed measurements without claiming speedup. At fixed evaluator support the ordinary Fibonacci binary is 895,464 bytes, versus 607,096 with manifest-selected support and 1,374,864 full. Show both comparisons.
