# Add ShenOSKernel 43.7 to the ports, keeping 43.4

Shared brief for the agents doing one port each. Read all of it.

You are a subagent. Don't run memo.

The user's instruction: "Go implement that. for all the ports i maintain (basically all of it,
except scheme, and i help on shen-cl, and shen-jit), spin up sonnet subagents to have those
support latest Shen. should all be in ../, clone repo w/ gh as needed"

## Rules

- Edit only your own port. Do not edit Yggdrasil or Bifrost; report what they need.
- Work in a new worktree: `git -C <repo> fetch origin`, then
  `git -C <repo> worktree add <repo>-k437 -b kernel-43.7 <default branch on origin>`.
  Do not touch the primary checkout, other worktrees or `*-k4311` directories.
- Commit on `kernel-43.7`. **Never push.** No pull requests, issues or comments anywhere,
  and nothing at all on upstream (non-pyrex41) repositories.
- If the global leak-guard git hook blocks a commit, do not bypass it (`LEAKGUARD_SKIP`,
  `--no-verify` or editing its patterns). Leave the work staged and report the matched lines.
- Toolchains come from the port's own flake: `nix develop path:<worktree> -c ...`.
  Several tools are not on PATH.
- This Mac is shared with other agents and scans every file. Give every long command a
  `timeout`, use at most `-j4` / `-p 2`, run servers and suites in their own process group,
  kill your leftovers, never use a wide `pkill`. Do not run `nix-collect-garbage`.
- Keep temporary files in your own subdirectory of the scratchpad you were given.
- Report a thing as passing only if you ran it. Anything else is UNKNOWN, and say why.

## The kernel

- Community ShenOSKernel 43.7, `Shen-Language/shen-sources`, tag `shen-43.7`, tag object
  `4112f674b3d22a962324564b512bfcc2f9ee90ae`, commit `7b1d1305a4acab575cffda344c6048b14b0e37c7`.
- Asset `ShenOSKernel-43.7.tar.gz`, SHA-256
  `55911dd95b719aa0eaeff8fbd926fcbbb9cfafab04dc01f6e283750b9461e487`.
- 43.4: tag `shen-43.4`, commit `f34b307b490880eedcfe1f5e5d3cc24ca3d2602e`, asset SHA-256
  `15e7972e6bf0cd65d37c2eba85750b8839d2dbadda41027eae0c88e5017a2756`.
- See how the port moved to 43.4 (`git log`).

## Backwards compatibility (the user's requirement; replaces any "43.7 only" reading)

The user: "ideally the ports can be backwards compatable no? at least for what they once
supported. like everytime new version comes of shen, they should support it and what they did
before i eman"

- A new kernel is **added**. Nothing the port supports today is dropped: 43.7 and 43.4.
- Convention, in the port's existing layout: one kernel directory per version
  (`klambda/<version>/` or the equivalent), and the selection is `SHEN_KERNEL=<version>`:
  a build variable where the kernel is compiled in, also an environment variable at run
  time where the port loads kernel KL at boot. Default: 43.7. An unknown version is an
  error that lists the supported ones.
- `(version)` reports the selected kernel.
- Natives, overrides and compiler special cases must be right for **each** kernel. Where
  they differ, detect the feature in the loaded kernel (for example whether it defines
  `shen.dict-index`) rather than comparing version strings, so Yggdrasil slices work too.
- The Yggdrasil builder is certified for both: no warning on either.
- Adding the next kernel should be a new directory plus one list entry, plus whatever the
  diff really requires. Document that step in the README. Keep the sync/fetch script
  checking each archive by hash.
- Acceptance runs once per kernel: `(version)`, that kernel's own test suite, the port's
  tests, and the dictionary check. CI covers both.

## The most important step

Diff `klambda/` of 43.4 against 43.7. List the changed, added and removed defuns, and check
each one against the port's native overrides and compiler special cases. An override that
still implements 43.4 behaviour passes boot and is wrong. Known changes: 43.5 changed the
portable dictionary (including iteration order) and made the right-associated macros expand
in one pass, and added namespace export/import/shadow; 43.6 fixed list patterns inside custom
patterns; 43.7 changed stlib exports and added `read-data` / `eval-data` (matters only if you
ship stlib).

Found on shen-lua, check yours: 43.5 changed which bucket a key goes in
(`shen.dict-index` in `dict.kl`). A native `get` / `put` / `unput` / `arity` or native
dictionary that copies the 43.4 rule disagrees with the kernel code and passes boot. Add a
test that writes through the kernel path and reads through the native one, and the reverse.
Also run `regressions/long-forms.shen` from the 43.7 tests: deeply nested forms broke a
compiler limit there.

## Yggdrasil builder gate

If the port has a Yggdrasil stage-2 builder (`yggdrasil-build`): it must fail on a
`manifest-version` it does not know (current versions: 3 and 4; keep any older ones already
accepted), and only **warn** on a `kernel-version` it is not certified for. It is certified
for 43.4 and 43.7. Never hard-reject a kernel version.

## Acceptance

1. `(version)` prints the selected kernel; 43.7 by default.
2. Each archive's own test suite on its kernel, with pass and fail counts. Do not assume 154.
3. The port's own tests and lint, as its CI runs them.
4. If Yggdrasil has a target for this port, run its goldens:
   - make a private copy: `git -C ../yggdrasil archive main | tar -x -C <scratch>/ygg`
   - `cd <scratch>/ygg && YGGDRASIL_HOST=<jit host given in your prompt>
     YGGDRASIL_SHEN_<PORT>_DIR=<your worktree> timeout 900 ./scripts/parity-gate.sh
     --targets <target> --min-targets 1`
   - the variable names are the `dir_env` fields of `builders.json`.
5. Run each failing check on the untouched default branch too, so a pre-existing failure is
   labelled as such.
6. Update version pins, CI, README and version strings that name the old kernel.
   Do not tag or release, and do not invent a release number beyond what a pin requires.

## Receipt

End with, in under 60 lines: worktree path, HEAD SHA, base SHA, what changed and why, each
command run with its result and counts, the changed-defun check, anything Yggdrasil
(`builders.json` facts, `builders/<target>`) or Bifrost (`adapters.json`) needs, and every
UNKNOWN or blocker.
