# Proof and evidence ledger

For the exact ordered full B and reduced R, independently fixed port E and inert W,
WellFormed(E,B) ∧ Accept(E,B,R,W) must imply Behaviors(E,B) = Behaviors(E,R)
for every permitted input and environment strategy. Include ordered requests,
responses, output, values, errors, exit, termination and divergence. Assume
unbounded abstract resources. Refuse higher-order observations until modeled.
All rows below are UNKNOWN for this statement. Dependencies are prerequisites,
never axioms. No open row may be imported into a proof.

| Goal | Required judgment | Uses | Falsifier or missing case |
|---|---|---|---|
|T01|Unique decoding of all ordered files|–|trailing form|
|T02|Decoded bytes and order equal published bytes and order|01|symlink swap|
|T03|Expected proposition binds E,B,R and allowed theory|02|profile substitution|
|T04|Retained bodies identical under ordered lookup|01|duplicate binding|
|T05|Every port, boot and application root and reachable edge retained|04|dead cycle with live incoming call|
|T06|Every reachable dispatch resolved at exact arity|05|partial call|
|T07|Every reachable lookup agrees by state invariant|04–06|delayed callback|
|T08|Boot steps preserve related stores, tables and failures|07|untaken conditional write|
|T09|Primitives agree on related arguments and responses|03|native override|
|T10|Related environments and continuations simulate each step both ways|07–09|exception handler|
|T11|External traces agree under adaptive responses|10|reordered output|
|T12|Normal results and exit agree|10|escaping function|
|T13|Exceptional results agree|10|rewritten error|
|T14|Infinite runs correspond with silent progress|10|silent loop|
|T15|Deletion preserves all observations|11–14|missing boot observation|
|T16|Abstract acceptance entails preservation|03,15|unsupported rule|
|T17|Executable success implies abstract acceptance|01–03,16|forged verdict|
|T18|Replay instantiates preservation on this snapshot|02,16,17|stale proof|

T07 requires induction over reachable states including boot. The K14
lookup_trace_preserved premise assumes avoidance. Its symbolic bodies rely on
the byte-span adapter. The finite depth unary, read-only table and completed
direct-write models do not establish T07–T14. Trusted boundaries include
decoders, contract construction, logic and definitions, Shen compilation,
launcher, port and file handoff. Machine transfer is DEFERRED.

## 2026-12-30 development replay

Base d843bbf81c88ec3239d980a7fe43fda3ad0ec82f plus 444 working files,
including untracked sources. The isolated copy matched every entry in
[the pre-change manifest](replay/input.sha256), whose SHA-256 is
d8368d5a130caae4a2b893bedb712faf10e9a394c496eaeca1a38ce541d23b80.
The Makefile subsequently gained study targets. See [paper](study.pdf)
and [logic provenance](shen/PROVENANCE.md).

| Tool on Darwin arm64 | Executable SHA-256 |
|---|---|
|Go 1.27.0|a19a71df81715c12d9a7e81bab036c12696fec1ddbd4258b48a2131a9080b267|
|43.9 native JIT 0.24 installed and rebuilt|b45b6ae810813d9d44cc30d796fc847defb2ad1244b4a680c3e38629a9efdfea|
|K14 Holmake|0b193719d7dcb03119aa6c2ad330e1c8fab54ed8838e33a124d435ee85814321|

| Stage | Evidence | Next gate |
|---|---|---|
|M0 TESTED|make baseline counterexamples checker-test hol4-audit study-delta passed. [Fibonacci](replay/fib.json) lists name or zero-based action, before and after bytes and first obligation. Manifest changes are separate. Both sides use builtin for identical user bytes.|Keep computed-call as the failing ordinary control.|
|M1 TESTED|make equality-test checks typed congruence, alpha, beta and mutations. The rejection helper must itself fail on success.|Recursive proof with justified induction, private file replay and dependency audit.|
|M2 DEFERRED|Only deletion-v1 is exposed. No accepted v2 judgment exists.|Independent decoder and exact artifact proposition before publishing any candidate.|
|M3 CHECKED for syntactic deletion|make model-audit runs the Shen subsequence and absence checks plus independent K14 deletion replay on [fib](replay/fib-closure.json) and [symbolic](replay/symbolic-closure.json). Both retain 329,861 bytes versus v1 336,298. The parent maps are lexical witnesses, including data references. stack_safe and boot_then_app are PROVED for finite prefixes of a direct stack machine.|Distinguish passive data from callable values. Model shen.initialise registering eval and the path through shen.app to shen.arg->str. Establish T06–07 for actual dispatch.|
|M4 PROVED only in the literal model|ordered_literal_writes and intervening_read cover arbitrary ordered reads and writes plus final projections in bootScript.sml.|Derive the read set from continuations and port roots. Signature installation calls shen.assoc-> and is outside this rule.|
|M5 UNKNOWN|The existing adapter and compiled checker remain trusted.|Prove implementation refinement independently.|
|M6 TESTED in part|[Launches](replay/launches.json) include 76 configurations × 30 fresh processes with exact exit and stream checks against observer runs. Each closure file includes 12 fresh graph runs. The two ordinary and two strict results files preserve the paired outcomes.|Peak memory, steady execution, stock comparison, held-out corpus, offline packaged replay, related work and port qualification remain open.|

## Reproduction and interpretation

Use absolute paths for YGGDRASIL_HOST and HOLMAKE. Follow the
[builder instructions](README.md#replay) and run from the repository root.

```sh
make baseline counterexamples checker-test hol4-audit
make equality-test study-delta model-audit study-paper
w=$(mktemp -d)
go build -o "$w/yg" .
sh .github/build-shen-jit.sh "$w/builder" 0.24
sh scripts/observer-images.sh "$w/builder" "$w/ordinary"
YGGDRASIL_STRICT_CLI="$w/yg" sh scripts/observer-images.sh "$w/builder" "$w/strict"
make study-measure ORDINARY="$w/ordinary" STRICT="$w/strict" OUTPUT="$w/results"
"$w/yg" shake experiments/observers/symbolic.shen "$w/symbolic" --host builtin
wc -c "$w/symbolic/kernel.kl"
```

The built-in symbolic export measured 19,752 bytes. Never substitute ordinary
output for a refused strict request. See [the CLI manual](strict.md) for
the closed-port assumptions. The experimental bare-image adapter varies
evaluation support with the manifest or forces it on. Both policies reproduce
the computed-call mismatch. The three paired initialization failures count
as matched observations. No port is QUALIFIED by this study.

## 30 December 2026 · post-audit results

The [immutable input and replay register](../research/README.md) preserves the
earlier M0 discrepancy and the original stack statement. The complement of
a finite deletion list contains infinitely many strings, so the old sealing
premise was impossible for finite string tables. K14 now proves boot_then_app
using finite list membership, with recursive_example as an application
witness. The independent bundle proof still assumes avoidance.

M1 remains TESTED. The old checker accepted the wrong closed projection.
The repaired fresh name avoids active substitution keys. Both verdicts and
780 generated oracle comparisons pass. General substitution is OPEN.

M4 now includes replay_preserves_observations in bootScript. The Shen
producer walks backwards, while replay scans ahead to the next access
before accepting a drop. The HOL4 relation permits redundant retained
writes. No refinement theorem links the Shen checker to the relation.
Neither covers partial expressions, real registers or port effects.
T01–T18 remain UNKNOWN end to end. No deletion-v2 mode is enabled.

The new [service controls](../research/mac/services.json) use distinct
operations with a common success marker. The ordinary slices agree on this
input. Strict accepts arithmetic and refuses list, dictionary and input.
Keep both original controls. The 50% threshold and distinct verified
application kernels remain unmet. The next step is decoding actual boot
actions and proving the literal-only restriction before signature, lambda,
arity/export, macro and application-specific transformations.
