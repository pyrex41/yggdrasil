# POSIX image bundles

Build the optional Shen/JIT POSIX image bundle with the pinned host runtime.

```sh
export COMPOSE=/path/to/shen-compose
export YGGDRASIL_HOST=/path/to/shen-jit
scripts/build-posix-bundle.sh dist
(cd dist && shasum -a 256 -c checksums.txt)
scripts/verify-posix-bundle.sh dist/yggdrasil-posix-*.tar.gz
```

The archive includes the image, dynamic Shen adapters, KLambda inputs and
licenses. The existing Go release remains the broad compatibility path.

CI verifies the dynamic JIT archive against compose/tool.lock, compares
two clean builds on the same runner, checks the archive SHA-256, runs
the extracted launcher and uploads the archive and checksums together.
The targets are Ubuntu 24.04 and macOS 15, each on x86-64 and arm64. A matching
checksum confirms file integrity when obtained from a trusted build.
Packaging needs Python 3 and shasum. Running the image needs neither.
The archive offers two ways to run the same Shen application.

* Copy `yggdrasil-single` alone, optionally renaming it to `yggdrasil`. A closed
  Shen/JIT launcher restores the image, adapters and resources to a fresh
  private directory for each call. It passes the original arguments,
  working directory and standard streams to the image. It removes the
  private tree after normal completion or a reported application error.
* Keep the directory together and use `./yggdrasil` to avoid unpacking the
  image on each launch.

The single-file path needs an absolute, writable, executable TMPDIR
(default /tmp) with enough free space for the application and its working
files. An abrupt termination or machine failure can leave a private
`shen-app-*` directory. The CLI and external tool requirements match the
directory image. Preserve the accompanying licenses when redistributing.
The packaging tool accepts only trusted build trees. It loads their native
adapters and captures every ordinary file, with a 32 MiB limit per file.
The composition layer in `compose/layers/pack` selects executable files and
supplies the application's native entry arguments.

The builder invokes the pinned host through a relative directory link in
its private workspace. This keeps the installation path out of the saved
module roots. It clears SHEN_JIT_PATH and SHEN_JIT_IMAGE to isolate the
build from local overrides. CI moves the host to a different path for
the second build and removes the link before execution. Both archives
must match on the same runner. Native libraries still depend on the SDK
and compiler used for that target.

## Provisioning the build tools

From the repository root run the following with the target set to
`linux-arm64`, `linux-x86_64`, `macos-arm64` or `macos-x86_64` on
a machine of that architecture.

```sh
tools=$(mktemp -d)/tools
sh scripts/posix-tools.sh "$tools" "$target"
export YGGDRASIL_HOST="$tools/jit/shen-jit"
export COMPOSE="$tools/compose/shen-compose"
```

The Intel macOS job uses checksum-pinned source archives and requires
make and a C compiler. It builds the 0.4.0 composer with Shen/JIT 0.19
for the source position reader. The application still builds with 0.16.
The other jobs fetch pinned binaries. Only the application and its runtime
resources enter the archive.
