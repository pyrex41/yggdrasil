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

The plain yggdrasil.shen source remains the external-host reference.
Its kernel bootstrap can overwrite sibling .kl files. Choose --host builtin
when those files must be preserved. Keep the export directory separate
from the source directory.
