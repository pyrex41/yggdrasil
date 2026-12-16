# Self-hosting qualification

`yggdrasil.shen` is the implementation of the analysis. The command-line
wrapper can therefore use Yggdrasil itself to produce both the complete
kernel artifact and the reachable artifact for its own source. The check is
reproducible and does not use output left in the checkout.

Run it with a Shen 43.7 stage-1 host:

```sh
YGGDRASIL_HOST=/path/to/shen-jit scripts/self-host.sh
```

The script performs the following checks.

- Synchronizes the pinned 43.7 kernel and verifies its SHA-256 digest.
- Builds a fresh Yggdrasil executable.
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

The current eval-capable shaker retains the full kernel. Full and sliced
artifacts exercise distinct emission paths but provide no size reduction.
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

## Kernel catalog

Both executables print the same generated `kernels` report. The build
runs `shen/catalog.shen` against `versions.json` using Shen/JIT's JSON
module. It sorts dotted version components numerically, then groups host
releases by kernel. After updating the pins, run the self-host script
with `--write` and review `generated/kernels.txt`. CI regenerates it,
compares it with the original renderer retained in the Go tests, and
compares the two installed commands.
