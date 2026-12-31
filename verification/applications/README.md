Run `make preservation-applications` from the repository root. Six archived
strict pairs and the primitive inventory are checked separately from fresh
bare-image launches of five variants per original application. Each fresh
trial lowers and boots a new image, compares two launches, then times one
additional process including startup. The adapter supplies initialization
stubs and an entry function. See experiments/observers/standalone.py.
`make preservation-benchmarks` prints raw results and median absolute
deviations. No isolated cold-cache or stock JIT correspondence claim follows.
