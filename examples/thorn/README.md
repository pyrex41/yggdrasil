# Four ways to launch a THORN problem

Use the [Shen/JIT THORN branch](https://github.com/pyrex41/shen-jit/tree/8b59aee)
in a sibling directory. From the Yggdrasil repository root run

```sh
jit=../shen-jit-thorn
make -C "$jit" deps
make -C "$jit" stlib thorn-image
sh scripts/sync-kernel.sh
go build -o ./ygg .
python3 -Bu examples/thorn/bench.py "$jit" ./ygg --audit
python3 -Bu examples/thorn/bench.py "$jit" ./ygg
```

The driver copies the bundled Schubert, Meaning, Set and Groups problems
to a temporary directory. It runs four configurations in rotating order.

| Configuration | Input | Launch |
| --- | --- | --- |
| Stock | Shen source | Load THORN and the problem |
| Yggdrasil | Exported user KLambda | Load THORN and the problem |
| Optimized | Shen source | Launch the closed executable |
| Yggdrasil + optimized | Exported user KLambda | Launch the closed executable |

The export uses the THORN host. Both exported cases consume the user file
listed in the manifest, with Shen/JIT providing the kernel. The optimized
cases specialize the prover and prepare the database once. Each launch
runs the queries. Use one trusted database per process.

The audit checks each query against stock source, allowing a uniform shift
in generated names. The timings check inference counts, unproved goals and
the final proof. The driver reports child CPU milliseconds on Unix and,
on macOS with hardware counters, billions of instructions retired in
separate runs. It prints four-run medians and individual samples. Export,
closed build and first launch are separate single measurements.
