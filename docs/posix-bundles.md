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
The targets are Ubuntu 24.04 on x86-64 and arm64, and macOS 15 on arm64. A matching
checksum confirms file integrity when obtained from a trusted build.
Packaging needs Python 3 and shasum. Running the image needs neither.
Extract the entire directory and keep its files together.

The builder invokes the pinned host through a relative directory link in
its private workspace. This keeps the installation path out of the saved
module roots. It clears SHEN_JIT_PATH and SHEN_JIT_IMAGE to isolate the
build from local overrides. CI moves the host to a different path for
the second build and removes the link before execution. Both archives
must match on the same runner. Native libraries still depend on the SDK
and compiler used for that target.
