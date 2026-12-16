# Diagnostic profile

From the repository root, run the following with shen-compose 0.4.0.

```sh
mkdir -p compose/generated
shen-compose --config compose/compose.shen --list
shen-compose --config compose/compose.shen
shen-compose --config compose/compose.shen --check
shen-compose --config compose/compose.shen --review-against .
```

The layer counts invocations of ygg.bootstrap-files using a diagnostic
global. The production source stays unchanged. The workflow verifies the
tool archive against tool.lock, regenerates twice, tests drift on a
modified source copy and observes the counter on a real bootstrap.

## In-memory compilation

The embedded Shen/Go worker uses compose/memory.shen. The saved JIT
image stacks the frozen-kernel layer on the same compiler changes in
compose/image.shen. The compiler follows KLambda/43.7/load.kl, retaining
list forms, the special fail definition and normal .kl naming. It passes
forms to the analysis directly. No intermediate file is opened beside
the source. Changing the pinned kernel requires rechecking bootstrap,
shen.partial, shen.write-kl and shen.write-kl-h against this layer.

Run the following from the repository root to inspect the effective edits.

```sh
shen-compose --config compose/memory.shen --list
shen-compose --config compose/image.shen --list
shen-compose --config compose/memory.shen --review-against .
```

Both distributions also supply the memory profile to external hosts.
The Go build embeds generated/yggdrasil.shen for offline installs, and the
POSIX build composes that file in its staging directory. Keep the requested
output directory separate from the sources.

The original yggdrasil.shen remains a test reference. Its disk bootstrap
can overwrite sibling .kl files. scripts/build-reference.sh uses a Go build
overlay to select this implementation in a separate executable. Run it
only on disposable source copies. scripts/verify-image.sh checks that the
two builds really do behave differently on an existing sibling .kl file.

## Shared kernel lists

The image recipe applies the sharing layer after the memory and frozen
kernel layers. During snapshot construction, a local vector indexes
immutable cons cells. Each cell gets a bucket from its two children.
The hash is only an accelerator. A structural comparison must succeed
before a cell can be reused. An independent equality check covers every
row before the image is saved. Only the resulting lists survive. The
temporary table is local and application input never enters it.

To compare the reference and release recipes, run these commands with
the same pinned Shen/JIT and shen-compose.

```sh
scripts/build-image.sh --reference /tmp/ygg-plain
scripts/build-image.sh /tmp/ygg-shared
wc -c /tmp/ygg-plain /tmp/ygg-shared
scripts/verify-image.sh
```

The reference recipe retains the memory and frozen kernel layers. The
verification compares saved sizes, rebuilt bytes, exported kernels,
both manifests and actual Fibonacci execution. Extra build definitions
can change generated variable names. The two hosts need not emit the
same spelling for bound variables. All dynamic compiler and typechecker
entry points remain available. No standalone kernel functions were
removed by sharing.
