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
