# Self-hosting qualification

`yggdrasil.shen` is the implementation of the analysis. The command-line
wrapper can therefore use Yggdrasil itself to produce both the complete
kernel artifact and the reachable artifact for its own source. The check is
reproducible and does not use output left in the checkout.

Run it with the pinned Shen/JIT 0.16 and shen-compose 0.4.0. Use
`COMPOSE` to select an absolute composer path when needed. The
`--bootstrap` mode generates the catalog and both KLambda modules
from source without a previous executable or Go. The initial image
stacks the in-memory compiler, frozen-kernel and shared-list layers. It shakes the
launcher, original application and memory-only application twice in
fresh directories and checks every output
before copying the generated inputs. The full verification also needs Go.

```sh
YGGDRASIL_HOST=/path/to/shen-jit scripts/self-host.sh
```

The script performs the following checks.

- Synchronizes the pinned 43.7 kernel and verifies its SHA-256 digest.
- Builds a fresh saved image, uses it to generate the release inputs
  and compares those to the checked-in files.
- Builds a fresh Go executable for independent host comparisons.
- Produces two full (`--no-shake`) and two reachable self-artifacts in fresh
  directories.
- Requires repeated full outputs, repeated sliced outputs and the sliced
  machine manifest to be byte-identical.
- Requires the full manifest to say `shaken=false` and the sliced manifest to
  omit that marker, which is the schema's representation of a shaken output.
- Loads both emitted applications into separate Shen/Go VMs and calls
  `yggdrasil.shake` on the Fibonacci fixture in each. Compares the kernel,
  user program, and both manifests against each other and the native CLI's
  built-in worker. All four files must exist and be nonempty.
- Checks the generated controller against the committed release image.
  Regenerate with Shen/JIT 0.16 and `scripts/self-host.sh --write`, then
  repeat without the option. Generated names depend on the bootstrap host.
- Replays the self-export from the saved image in a fresh VM without
  installing fast kernel overrides. Its downstream Fibonacci export must
  match the external full, external sliced and built-in workers.

The current eval-capable shaker retains the full kernel. Full and sliced
artifacts exercise distinct emission paths but provide no size reduction.
The [sharing layer](../compose/README.md#shared-kernel-lists) separately
reduces the saved image by reusing equal immutable subtrees of the
kernel and its call graph. This leaves the exported kernel unchanged.
Other downstream builders require separate qualification.

## Launcher bootstrap

The parent process evaluates `generated/cli.kl` before choosing a host.
Its source in `shen/cli.shen` uses KLambda primitives and local definitions.
It selects the command and moves options ahead of positional arguments.
Go still decodes flag values and invokes the corresponding effect handlers.
The worker runs separately, so the launcher needs no kernel initialization.

The built-in shaker compiles the launcher twice. The check requires byte
identity between those builds and the committed image. Shen/JIT produces
its own full and sliced builds, which must also agree on launcher bytes.
The two hosts allocate different variable names. Each host's launcher
runs against 192 cases from the old parser in a fresh process. This tests
behavior on those cases and does not prove equivalence for all arguments.

## Standalone Shen/JIT image

A second build path produces a native executable without Go. Use the
Shen/JIT 0.16 and shen-compose 0.4.0 binaries pinned in compose/tool.lock.

```sh
export YGGDRASIL_HOST=$(command -v shen-jit)
sh scripts/build-image.sh ./ygg-image
mkdir -p out
./ygg-image shake tests/fib.shen out
sh scripts/verify-image.sh
```

The verification script also builds the Go CLI as a reference. Only the
build script is needed to create the image. Keep the Shen/JIT and Shen
kernel licenses with any distributed image.

The image layer changes three expressions. It captures the parsed kernel
at build time, reads the dependency graph from the image and suppresses
the disk cache write. The entry point restores the kernel function marks
needed for reachability. JIT's open mode permits user definitions during
typechecking. No runtime source checkout or kernel directory is needed.

On arm64 macOS two clean builds produced identical 3,869,320-byte images.
The check compares kernels and both manifests for ordinary, full and
pruned Fibonacci exports. It evaluates both user files on Shen/JIT,
compares facts and a trace, accepts and rejects typed fixtures, and
compares the kernel and text manifest from shaking Yggdrasil itself.
The user KLambda contains host-specific variable names. The Fibonacci
execution uses a live host and does not establish independent execution
of every emitted kernel.

This is an alternate build. It requires existing output directories,
leaves compiler side files by the input, and exposes the Shen diagnostics.
Shake accepts --kernel, --prune-init, --no-shake and --port-reads.
Facts accepts --port-reads. Check and why (including --trace) are supported.
Pass option values as separate arguments. Other options and commands fail explicitly.
External host selection, the full CLI contract, and cross-platform image
delivery remain with the default distribution.

## Process-enabled POSIX image

Use the dynamic Shen/JIT 0.16 distribution with its lib directory and a
C compiler at build time. The output directory must be new. Run the
launcher from a trusted installation and keep the directory together.

```sh
sh scripts/build-image.sh --posix ./app
./app/yggdrasil shake tests/typed-ok.shen nested/out --typecheck
VERIFY_POSIX=1 sh scripts/verify-image.sh
```

This profile adds recursive directory creation and a separate check
process. It needs no installed Shen or Go at runtime. The launcher enters
the installation directory to resolve the upstream process and filesystem
adapters. A libc chdir call restores the caller's working directory before
dispatch, preserving relative loads and file effects. The built-in host
here is the saved Shen/JIT image. The POSIX profile uses an explicit
`--host` first, then an existing launcher named by YGGDRASIL_HOST or
BIFROST_SHEN_JIT, then the built-in worker. Use `--host builtin` to
force an offline run. The Go CLI also searches sibling trees and PATH.
An external invocation has a 295-second deadline inside the 300-second
Bifrost parity check. YGGDRASIL_LONG_HOST=1 permits 590 seconds.
The Bifrost POSIX image selects this for Julia with a 600-second outer
deadline. For the much larger task of exporting Yggdrasil itself on Julia,
YGGDRASIL_LONG_HOST=self allows 1,790 seconds. The first attempt on macOS
arm64 reached the previous 590-second limit. Pass `--host /absolute/path/to/shen-jit` or the equivalent Scheme
launcher to run the bundled source on an external host. A private working
directory holds links to that source and its kernel and any generated
cache. Both launchers use the same Shen expression encoder for the eval
protocol. Both accept fixed arguments, for example
`--host "/usr/bin/env /opt/shen-jit"`. Both launchers preserve a complete executable path containing spaces
and resolve explicit relative paths before changing working directory.
Otherwise the POSIX image splits on ASCII whitespace and the Go launcher
uses strings.Fields. Neither interprets shell syntax. For hosts such as Shen/Lua, pass
`--eval-style positional` with the launcher. The POSIX image writes a
driver in its private working directory. It loads the bundled shaker
and invokes the same encoded expression as the default subcommand mode.

An attempted isolate check on Shen/JIT 0.16 with tests/typed-ok.shen
failed with `shen.*source-form-handlers* has no value`. Isolates start
with unbound globals and only the builder can evaluate definitions.
Instead, the process profile starts a fresh copy of the executable,
limits checking to 120 seconds and 1 MiB per output stream, and requires
successful exit and exactly one complete success record for the embedded
kernel before creating the output directory. Typechecking executes user
code. The child isolates language state, while filesystem effects persist.

Verification relocates the bundle, compares independently rebuilt images,
checks that the typed kernel and user code match an unchecked export,
checks the extra manifest records, and rejects invalid input and duplicate
success records before writing artifacts. Both profiles share the image
layer, CLI planner and dispatcher.

## Kernel catalog

Both executables print the same generated `kernels` report. The build
runs `shen/catalog.shen` against `versions.json` using Shen/JIT's JSON
module. It sorts dotted version components numerically, then groups host
releases by kernel. After updating the pins, run the self-host script
with `--write` and review `generated/kernels.txt`. CI regenerates it,
compares it with the original renderer retained in the Go tests, and
compares the two installed commands.

## Reusing export directories

The default launcher stages each shake and facts export in a fresh
subdirectory. The POSIX image does this for external hosts. Both require
new kernel and manifest files and verify that declared user files exist,
including loader modules whose generated code may be empty. Both require
the relations listed by ygg.fact-relations, even when a relation has no
rows. A failed host leaves the previous output in place. After validation
the launchers replace files individually. An interruption while publishing
can leave a partial update. Use a new directory for each qualification run.


## Checking compilation without intermediate files

The embedded worker ships the memory-only export. The saved JIT build
also freezes the graph. scripts/self-host.sh independently executes both
the original and memory-only self-exports with accelerated overrides
disabled, then compares downstream programs, kernels and manifests.
scripts/verify-image.sh checks that a multi-file program and a rejected
initialization leave pre-existing sibling files untouched. It also checks
the special fail definition from the pinned kernel writer.

The initial macOS arm64 comparison used the original saved image at
6f1fe59 as the reference. Across the 28 test inputs and the application,
both images rejected init-order-bad and agreed on every kernel and both
manifests for successful builds. Bifrost compared the 30 user modules
with lexical binding normalization. This comparison covers the tested
inputs only. The normal external launchers load the memory profile. For independent
comparisons scripts/build-reference.sh selects the original external
source with a build overlay. Its internal worker still uses the composed
KLambda, so pass an explicit external host for reference runs.
