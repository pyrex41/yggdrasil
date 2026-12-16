# Inspecting a specialized THORN program

Keep Shen/JIT responsible for deciding what survives in the executable.
Yggdrasil can inspect the specialized program, but its source view misses live
functions. The experimental size reduction below comes from changing how an
idle vector is stored. It can change proof results on other inputs.

Use the [pinned build instructions](../README.md) through kernel sync.
Install shen-compose separately (tested with 0.4.0) on PATH or set COMPOSE
to its absolute path. From the Yggdrasil root, choose two new output directories.

```sh
python3 -Bu examples/thorn/post.py ../shen-jit-thorn --rounds 12 --output /tmp/thorn-full
python3 -Bu examples/thorn/post.py ../shen-jit-thorn --rounds 12 --startup --output /tmp/thorn-start
```

The driver composes temporary copies of thorn-program.shen, checks the layers
and writes per-fixture JSON samples. Full runs also save closed-image reports.
Only run the supplied fixtures. The unsafe variants are deliberate negative controls.

## Where the pass runs

THORN runs problem setup and prepares dispatch. In cached builds memoization
has already been configured, but search starts only when the executable runs.
Each query starts with a fresh cache. Before save-closed, the inspect layer
uses Yggdrasil's function-calls and reach on definitions recovered via ps.
For cached Schubert, main and dispatch roots missed 33 of 110 named function
cells in the JIT report. Including query symbols, memoization and fallback
still missed 18. Saved source can be absent or stale after runtime replacement.
The JIT also sees closures and heap references. These counts cover named
function cells only.

## Results on macOS arm64

All 15 queries across four problems matched the branch's same_proof checks
in all five variants with caching both off and on (150 comparisons).
The table compares cached base → guarded. Times are milliseconds.
Build is a single sample with closed reporting enabled. Run and peak RSS
are medians of 12 whole processes measured with /usr/bin/time. Startup is
a separate 12-run median with a flag that exits before search in both builds.

| Problem | Executable bytes | Build | Run | Startup | Peak KiB |
|---|---:|---:|---:|---:|---:|
| Schubert | 852744 → 773100 | 110.8 → 125.1 | 15.3 → 15.2 | 3.570 → 3.705 | 18952 → 18976 |
| Meaning | 1014752 → 935092 | 162.9 → 181.4 | 252.6 → 250.6 | 3.708 → 3.791 | 44520 → 44528 |
| Set | 1076752 → 997180 | 196.6 → 200.2 | 35.2 → 35.8 | 3.749 → 3.536 | 28656 → 28680 |
| Groups | 631572 → 551940 | 48.1 → 59.4 | 8.9 → 8.3 | 3.777 → 3.907 | 4024 → 3912 |

Inspection alone saved no space. The trim layer empties the idle Prolog
vector pool, saving about 80 kB but breaking observer.shen. The rebuild
layer recognizes a particular vector layout and reconstructs it at startup.
That fixes observer.shen but breaks alias.shen, which keeps a reference
to the original pool. Guarded combines inspection and rebuilding with a
source check that skips packing for both counterexamples. Indirect access
can escape the check. Keep this out of the default compile path.

For smaller executables, a safer next experiment would encode repeated
vector entries compactly in Shen/JIT's image writer and restore the same
object graph, testing both contents and identity.
