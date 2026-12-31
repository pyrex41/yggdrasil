# Checking a deletion bundle

The experimental `--strict` path is for studying **definition deletion**.
Use it with trusted source and a closed port where the application is the
only client after initialization. Ordinary shakes still use the existing
optimizer. The strict path has a smaller supported language and retains far
more code.

## First run

From the repository root, with Go 1.27 and a fresh output directory name:

```sh
go build -o ./yggdrasil .
./yggdrasil shake --strict tests/fib.shen fib-bundle
./yggdrasil explain fib-bundle
./yggdrasil verify fib-bundle
./yggdrasil verify --hol4 fib-bundle
```

Only the final command requires HOL4 K14. Set `HOLMAKE` to the absolute
path of the K14 Holmake executable if it is outside PATH. The proof runs
in a fresh directory with a two-minute deadline. The portable Go launcher
owns these commands. The separate self-hosted Shen image does not expose
them.

Supply `--strict` immediately after `shake`. The prototype accepts a single
application file with a simple basename and no extra flags. It always uses
the built-in 43.9 full exporter. An existing destination is refused. A
refusal returns a nonzero status without publishing a candidate. To inspect
a successful extraction, compare `full/kernel.kl` and `reduced/kernel.kl`.
Both directories contain the same application bytes. The two derivative
manifests omit the full export's `shaken=false` marker.

## Reading the certificate

`contract.kl` identifies the execution assumptions. `certificate.kl` lists
deleted names in source order and records the SHA-256 of each file before
and after extraction. Verification reconstructs this canonical certificate
and the expected output from the full export. It compares complete bytes,
including both manifests. The digests do not authenticate the author or
bind the supplied application to its original Shen source. Preserve the
trusted full export independently if provenance matters.

The producer considers a definition for deletion only when its name occurs
once in the pinned full kernel and nowhere in the application. The checker
in [strict.shen](../checker/strict.shen) consumes parsed forms as data. It
checks the ordered subsequence, the deletion list, the permitted direct
calls and arities, and the absence of the removed symbols throughout
retained forms. The original initializer remains intact. The loader must
supply `shen.initialise` and must never implicitly invoke another kernel
entry, start a REPL or discover definitions by enumeration.

The application language admits recursion, conditionals, selected arithmetic
and list primitives, basic printing, `(external shen)` and
only direct empty? and length queries on `(value *macros*)`. It refuses dynamic application, unrestricted evaluation,
loading, computed names and weak initialization diagnostics. A refusal can
reflect incomplete analysis. It does not establish that an application
misbehaves. `tests/computed-call.shen` is a useful negative control.

## What HOL4 proves

| Result | Scope |
|---|---|
| `checked_deletion` | A typed finite-row checker implies equal evaluation for every input and depth in a unary recursive model. |
| `table_guard_sound` | In a read-only query model, arbitrary table projections and conditionals agree provided the scan covers all mentions and the guarded path retains both tables. |
| `direct_write_executed` | A direct writer in the completed-action model occurs in the effect list. Conditional writes alone do not qualify. |
| `bundle_deletes` | The ordered definition lists extracted from this bundle differ by deletions. Retained bodies are shared symbolic parameters. |
| `bundle_lookup` and `bundle_trace` | Every lookup outside the deletion set agrees, including adaptive finite request sequences whose full execution never requests a deleted name. |

The HOL4 adapter compares complete definition spans in the pinned writer's
format. It assigns matching spans the same symbolic body. This adapter,
the Go reader, the host and the compilation of the Shen checker remain
trusted. The replay proves a property of those rows. The application and
manifest checks run outside HOL4.

**OPEN** remains the correct status for general Kλ preservation. We have
yet to derive the lookup premise from all executable boot and application
paths, prove the checker implementation refines its specification, and
relate effects, errors and divergence to actual port execution. The
experimental commands make no native code correctness claim.

## Reproduction

With `YGGDRASIL_HOST` pointing to an absolute JIT 0.24 path, run
`make checker-test` to regenerate the checker in a temporary directory
and compare the embedded image. `make hol4-audit` also rebuilds the model
theories and checks a new Fibonacci bundle. For the six standalone pairs
use the disposable source build described in the [experiment](README.md).

```sh
YGGDRASIL_STRICT_CLI="$PWD/yggdrasil" sh scripts/observer-images.sh \
  "$PWD/.tools/jit024" "$(mktemp -d)/strict"
```
