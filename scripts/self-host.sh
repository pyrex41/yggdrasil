#!/bin/sh
# Build and qualify Yggdrasil shaking its own Shen source.
#
# This is intentionally a release-style check.  It uses a fresh staging
# directory, a pinned kernel fetched by sync-kernel.sh, and a separately
# selected stage-1 host. Compare generated outputs to the release input.
set -eu

SELF_ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
SELF_HOST=${YGGDRASIL_HOST:-}
SELF_KEEP=${YGGDRASIL_SELF_KEEP:-0}

if [ -z "$SELF_HOST" ]; then
  for candidate in \
    "$SELF_ROOT/../shen-jit/build/shen-jit" \
    "$SELF_ROOT/../shen-jit-0.16-macos-arm64/shen-jit" \
    "$(command -v shen-jit 2>/dev/null || true)"; do
    if [ -x "$candidate" ]; then SELF_HOST=$candidate; break; fi
  done
fi
[ -n "$SELF_HOST" ] || { echo "self-host: set YGGDRASIL_HOST to Shen/JIT 0.16" >&2; exit 3; }

SELF_TMP=$(mktemp -d "${TMPDIR:-/tmp}/yggdrasil-self.XXXXXX")
cleanup_self() {
  if [ "$SELF_KEEP" = 1 ]; then
    echo "self-host: kept $SELF_TMP" >&2
  else
    rm -rf "$SELF_TMP"
  fi
}
trap cleanup_self EXIT INT TERM

sh "$SELF_ROOT/scripts/sync-kernel.sh"
cp "$SELF_ROOT/versions.json" "$SELF_ROOT/shen/catalog.shen" "$SELF_TMP/"
(cd "$SELF_TMP" && "$SELF_HOST" eval -m json -l catalog.shen >/dev/null)
# Use only source, the pinned kernel, shen-compose and Shen/JIT to create
# the first application. No previous compiled controller is needed.
cp "$SELF_ROOT/yggdrasil.shen" "$SELF_ROOT/shen/cli.shen" "$SELF_TMP/"
YGGDRASIL_HOST="$SELF_HOST" YGGDRASIL_CATALOG="$SELF_TMP/kernels.txt" \
  "$SELF_ROOT/scripts/build-image.sh" "$SELF_TMP/seed"
# The embedded VM has its own kernel and graph. Apply only the compiler
# layer here and keep the original source for independent self-export.
mkdir "$SELF_TMP/memory"
(cd "$SELF_ROOT" && "${COMPOSE:-shen-compose}" --config compose/memory.shen --output "$SELF_TMP/memory")
for part in cli yggdrasil memory-engine; do
  input="$part.shen"
  if [ "$part" = memory-engine ]; then input=memory/yggdrasil.shen; fi
  for pass in first repeat; do
    mkdir "$SELF_TMP/$part-seed-$pass"
    (cd "$SELF_TMP" && ./seed shake "$input" "$part-seed-$pass" >/dev/null)
  done
  diff -ru "$SELF_TMP/$part-seed-first" "$SELF_TMP/$part-seed-repeat"
  if [ "$part" = memory-engine ]; then
    test -s "$SELF_TMP/$part-seed-first/yggdrasil.kl"
    cp "$SELF_TMP/$part-seed-first/yggdrasil.kl" "$SELF_TMP/yggdrasil.kl"
  elif [ "$part" = cli ]; then
    cp "$SELF_TMP/$part-seed-first/cli.kl" "$SELF_TMP/cli.kl"
  fi
done
case "${1:---check}" in
  --write|--bootstrap)
    mkdir -p "$SELF_ROOT/generated"
    cp "$SELF_TMP/memory/yggdrasil.shen" "$SELF_ROOT/generated/yggdrasil.shen"
    for file in kernels.txt cli.kl yggdrasil.kl; do
      cp "$SELF_TMP/$file" "$SELF_ROOT/generated/$file"
    done
    if [ "$1" = --bootstrap ]; then exit 0; fi ;;
  --check)
    cmp "$SELF_TMP/memory/yggdrasil.shen" "$SELF_ROOT/generated/yggdrasil.shen"
    for file in kernels.txt cli.kl yggdrasil.kl; do
      cmp "$SELF_TMP/$file" "$SELF_ROOT/generated/$file"
    done ;;
  *) exit 2 ;;
esac

"$SELF_ROOT/scripts/build-reference.sh" "$SELF_TMP/yggdrasil"
(cd "$SELF_ROOT/scripts/self-artifact-run" && go build -o "$SELF_TMP/self-artifact-run" .)

mkdir -p "$SELF_TMP/full-a" "$SELF_TMP/full-b" "$SELF_TMP/slice-a" "$SELF_TMP/slice-b"
"$SELF_TMP/yggdrasil" shake --no-shake "$SELF_TMP/yggdrasil.shen" "$SELF_TMP/full-a" --host "$SELF_HOST" >/dev/null
"$SELF_TMP/yggdrasil" shake --no-shake "$SELF_TMP/yggdrasil.shen" "$SELF_TMP/full-b" --host "$SELF_HOST" >/dev/null
"$SELF_TMP/yggdrasil" shake "$SELF_TMP/yggdrasil.shen" "$SELF_TMP/slice-a" --host "$SELF_HOST" >/dev/null
"$SELF_TMP/yggdrasil" shake "$SELF_TMP/yggdrasil.shen" "$SELF_TMP/slice-b" --host "$SELF_HOST" >/dev/null

cmp "$SELF_TMP/full-a/kernel.kl" "$SELF_TMP/full-b/kernel.kl"
cmp "$SELF_TMP/full-a/yggdrasil.kl" "$SELF_TMP/full-b/yggdrasil.kl"
cmp "$SELF_TMP/slice-a/kernel.kl" "$SELF_TMP/slice-b/kernel.kl"
cmp "$SELF_TMP/slice-a/yggdrasil.kl" "$SELF_TMP/slice-b/yggdrasil.kl"
cmp "$SELF_TMP/slice-a/yggdrasil.manifest" "$SELF_TMP/slice-b/yggdrasil.manifest"

grep -q '^shaken=false$' "$SELF_TMP/full-a/yggdrasil.manifest.txt"
! grep -q '^shaken=false$' "$SELF_TMP/slice-a/yggdrasil.manifest.txt"
grep -q '^user=yggdrasil.kl$' "$SELF_TMP/slice-a/yggdrasil.manifest.txt"

# Run the emitted full and sliced artifacts in an independent Shen-Go
# stage-2 VM. The working directory is intentional because the artifact's
# initialization validates the KLambda tree of the kernel it runs on.
YGGDRASIL_ARTIFACT_ROOT="$SELF_ROOT" "$SELF_TMP/self-artifact-run" "$SELF_TMP/full-a" full
YGGDRASIL_ARTIFACT_ROOT="$SELF_ROOT" "$SELF_TMP/self-artifact-run" "$SELF_TMP/slice-a" slice

# The launcher selects its host before loading any kernel. Compile it
# through both the external host and the self-contained worker.
cp "$SELF_ROOT/shen/cli.shen" "$SELF_TMP/cli.shen"
for mode in full slice; do
  setflag=""
  if [ "$mode" = full ]; then setflag=--no-shake; fi
  "$SELF_TMP/yggdrasil" shake $setflag "$SELF_TMP/cli.shen" "$SELF_TMP/cli-$mode" --host "$SELF_HOST" >/dev/null
done
"$SELF_TMP/yggdrasil" shake "$SELF_TMP/cli.shen" "$SELF_TMP/cli-builtin" --host builtin >/dev/null
cmp "$SELF_TMP/cli-full/cli.kl" "$SELF_TMP/cli-slice/cli.kl"
# Bootstrap hosts allocate different variable names. Run each actual image
# in a fresh VM against the pre-migration parser instead of erasing names.
"$SELF_TMP/yggdrasil" shake "$SELF_TMP/cli.shen" "$SELF_TMP/cli-repeat" --host builtin >/dev/null
cmp "$SELF_TMP/cli-builtin/cli.kl" "$SELF_TMP/cli-repeat/cli.kl"
for image in cli-slice cli-builtin cli-seed-first; do
  (cd "$SELF_ROOT" && YGGDRASIL_TEST_LAUNCHER="$SELF_TMP/$image/cli.kl" go test -count=1 -run '^TestLauncherParity$' .)
done

for name in kernel.kl yggdrasil.manifest yggdrasil.manifest.txt; do
  cmp "$SELF_TMP/slice-a/$name" "$SELF_TMP/yggdrasil-seed-first/$name"
done
YGGDRASIL_ARTIFACT_ROOT="$SELF_ROOT" "$SELF_TMP/self-artifact-run" "$SELF_TMP/yggdrasil-seed-first" seed
YGGDRASIL_ARTIFACT_ROOT="$SELF_ROOT" "$SELF_TMP/self-artifact-run" "$SELF_TMP/memory-engine-seed-first" seed
# A shake uses the kernel it runs on. The pinned host runs 43.7 and the builtin
# engine the default kernel, so run the host-built engine on that one as well.
"$SELF_TMP/yggdrasil" shake "$SELF_ROOT/tests/fib.shen" "$SELF_TMP/builtin" --host builtin
"$SELF_TMP/yggdrasil" shake --no-shake "$SELF_ROOT/tests/fib.shen" "$SELF_TMP/default-kernel" --host builtin >/dev/null
cp "$SELF_TMP/slice-a/yggdrasil.kl" "$SELF_TMP/default-kernel/"
YGGDRASIL_ARTIFACT_ROOT="$SELF_ROOT" "$SELF_TMP/self-artifact-run" "$SELF_TMP/default-kernel" full
for file in kernel.kl fib.kl yggdrasil.manifest yggdrasil.manifest.txt; do
  test -s "$SELF_TMP/slice-a/downstream/$file"
  cmp "$SELF_TMP/full-a/downstream/$file" "$SELF_TMP/slice-a/downstream/$file"
  cmp "$SELF_TMP/yggdrasil-seed-first/downstream/$file" "$SELF_TMP/slice-a/downstream/$file"
  cmp "$SELF_TMP/memory-engine-seed-first/downstream/$file" "$SELF_TMP/slice-a/downstream/$file"
  cmp "$SELF_TMP/builtin/$file" "$SELF_TMP/default-kernel/downstream/$file"
done
full_bytes=$(wc -c < "$SELF_TMP/full-a/yggdrasil.kl" | tr -d ' ')
slice_bytes=$(wc -c < "$SELF_TMP/slice-a/yggdrasil.kl" | tr -d ' ')
echo "self-host: PASS host=$SELF_HOST full_user_kl=$full_bytes slice_user_kl=$slice_bytes"
