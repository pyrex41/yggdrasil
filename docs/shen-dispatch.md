# Shen dispatch and release evidence

The command launcher resolves a host once per command. An explicit
`--host builtin` or `YGGDRASIL_HOST=builtin` selects the compiled Shen worker.
Otherwise automatic selection preserves external host priority and falls
back to that worker. The child starts in the extracted resource directory,
boots the embedded kernel, loads the checked-in compiled application, and
calls `yggdrasil.dispatch` with typed request data. Each worker gets a new
VM. External hosts still support eval and positional drivers.

In the compatibility launcher, `ygg.select-host` in `shen/cli.shen` tries
the explicit command, then `YGGDRASIL_HOST`, then `BIFROST_SHEN_JIT`.
An explicit missing command reaches process launch so the caller sees the
error. Automatic discovery skips unavailable paths, tries sibling JIT,
Scheme and Wasm checkouts, then searches PATH for JIT, Wasm and Scheme.
A complete filename wins over splitting at whitespace. The Go callback
provides environment values, Unicode field splitting and OS path operations.

The POSIX image shares the environment order and `ygg.host-plan` with
the compatibility launcher. It retains its environment-only discovery
and writes a positional driver in its own workspace. The bare image
supports only the built-in worker.

Shen writes typecheck evidence directly into both manifest formats when the separate check worker succeeds. Plain shakes omit these fields.

Shen owns shake, full shake, facts, check, why and trace dispatch. The Go
boundary still handles request encoding, filesystem access, process
launch, embedding and caching, parsing result sentinels
and exit codes. Moving the remaining policy into Shen and eliminating
duplicate result parsing are open work. A standalone release still includes
the Shen/Go runtime. No external Shen executable is required.

## Evidence and remaining work

On 2026-12-15, on macOS arm64, JIT 0.16 bootstrapped both full and sliced
shakers. Each ran in Shen/Go and produced identical Fibonacci artifacts to
the built-in worker. Both kernels were 337,753 bytes. Eval remains reachable.
The native CLI also ran check, why and facts using the worker.
The Go suite passed with JIT 0.16. The Bifrost strict parity case passed on
JIT 0.16 and the Scheme port at 9aa804e. These checks do not qualify all
other downstream ports, platforms, or native installers.

See [kernel rebuild](kernel-rebuild.md) for source generation and
[self-hosting](self-host.md) for commands. The initial rollback point is
f05ae38. Keep the prior release available through platform qualification.

For the pinned Wasm host the launcher uses the checkout's local tsx CLI
with Node and a 4 MB stack. A PATH installation of tsx is the fallback.
Plain Node cannot load this host's TypeScript module graph. Rebuild the
port using npm ci --legacy-peer-deps followed by npm run bootstrap:shen.

## Reusing an output directory

The Go release and process-enabled POSIX launcher stage both built-in
and external exports. They verify the report, requested kernel, declared
user files and exact staged inventory before replacing destination files.
Facts use the fixed relation list. An existing directory or symlink at an
artifact path stops publication. Unrelated files remain untouched.

Reuse a directory for successive versions of the same program. If a user
file declared by the prior report still exists and would become stale,
the command refuses the update. Use a fresh directory for that new file
set. An old manifest alone cannot authorize deleting a file.

Both launchers save overwritten files locally and attempt rollback on
rename failures. The batch is not atomic for concurrent readers or a power
loss. Use a single writer and wait for a successful exit before consuming
artifacts. Check any remaining .ygg-backup- directories after an interrupted
update. The bare bootstrap image lacks the filesystem adapter and still
requires a fresh output directory.

### Launcher schema and rollback qualification

The command schema in `shen/cli.shen` supplies option types, defaults,
help, minimum argument counts and command sequencing. The embedded launcher
and both Shen/JIT images use `ygg.command-plan` to order and decode argv.
The schema is listed in help order. The decoder accepts single or double
dashes, inline values and the legacy boolean spellings. The last occurrence
of an option wins. The Go host prints prepared diagnostics and supplies
its native string quoting for a rejected value. Only the test oracle uses
the Go flag parser. `TestShenDecode` compares values and diagnostics against
that parser for every flag. The separate worker for typechecking still
exits before a shake starts.

The test-only layer in `compose/rollback.shen` interrupts publication
after one replacement. The POSIX qualification script compares the entire
destination with its pre-run copy. A separate Go test fails the last
rename. Neither layer nor failure injection enters the release image.
Both launchers also reject malformed prior inventories with duplicate
user declarations.

### Publication decisions shared by both launchers

The primitive controller in `shen/cli.shen` derives the expected filenames for shake and facts. It compares directory entries by their literal names, rejects empty declaration values and computes which previous user files are absent from the new export. A previous manifest never grants permission to delete a file. Both launchers use the same primitive Shen controller to save existing files, place the new export and recover completed moves in reverse order. A failed recovery step leaves subsequent restores enabled. The adapters check file kinds and perform one filesystem operation at a time. If restoration fails, inspect the remaining .ygg-backup- directory before retrying. A cleanup failure after all placements reports an error with the new export in place. Concurrent writers and power loss remain outside this guarantee. The Go adapter also checks native path locality before probing a previous filename.

Run `VERIFY_POSIX=1 sh scripts/verify-image.sh` to exercise both launchers with an external host that supplies blank rows, duplicate declarations, a same-count filename substitution and an extra artifact. Each rejection must leave the old directory unchanged.
