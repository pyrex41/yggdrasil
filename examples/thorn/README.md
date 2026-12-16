# Four ways to launch a THORN problem

Use the [Shen/JIT THORN branch](https://github.com/pyrex41/shen-jit/tree/89245d7c142a5aafe8936a26a09f31a190b32760)
on kernel 43.9 in a fresh sibling directory. The driver checks the revision and refuses tracked edits before
importing the proof checks. Build in the fresh checkout to avoid stale binaries. From the Yggdrasil repository root run

```sh
jit=../shen-jit-thorn
git clone --branch perf/thorn-standalone https://github.com/pyrex41/shen-jit.git "$jit"
git -C "$jit" checkout --detach "$(cat examples/thorn/shen-jit.rev)"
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

The Shen/JIT driver supplies the expected counts. Meaning adds three
queries to the kernel suite. Its stock run reports 56,646, 58,700 and
80,262,400 inferences. The audit checks each query against stock source, allowing a uniform shift
in generated names. The timings check inference counts, unproved goals and
the final proof. The driver reports child CPU milliseconds on Unix and,
on macOS when counters are available, billions of instructions retired in
separate runs. It prints four-run medians and individual samples. Export,
closed build and first launch are separate single measurements.

For an optional experiment that runs Yggdrasil **after THORN specializes the problem**
and before Shen/JIT saves it, see [post-specialization measurements](post/README.md).
