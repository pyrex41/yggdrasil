#!/bin/sh
# Build with only shen-compose, Shen/JIT and the release kernel snapshot.
set -eu
unset SHEN_JIT_PATH SHEN_JIT_IMAGE
profile=bare
recipe=compose/image.shen
if [ "${1:-}" = --reference ]; then recipe=compose/image-reference.shen; shift; fi
if [ "${1:-}" = --posix ]; then profile=posix; shift; fi
out=${1:?output executable path}
case "$out" in /*) ;; *) out="$PWD/$out" ;; esac
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
: "${YGGDRASIL_HOST:?absolute path to Shen/JIT 0.16}"
"$YGGDRASIL_HOST" --version | grep -F '43.7 (port ("native" "0.16")' >/dev/null
"${COMPOSE:-shen-compose}" --config "$recipe" --output "$work"
cp "${YGGDRASIL_CATALOG:-generated/kernels.txt}" "$work/kernels.txt"
cp -R KLambda shen/cli.shen shen/image.shen shen/image.shenmod "$work"
if [ "$profile" = posix ]; then
  mkdir "$out"
  jitdir=$(dirname "$YGGDRASIL_HOST")
  flags=-O2
  if [ "${OS:-}" = Windows_NT ]; then flags="$flags -Wl,--no-insert-timestamp"; fi
  for lib in fs process; do
    (cd "$out" && CFLAGS="$flags" sh "$jitdir/lib/build-$lib.sh" "shen-$lib.so")
  done
  if [ "${OS:-}" = Windows_NT ]; then
    "${COMPOSE:-shen-compose}" --config compose/windows.shen --output "$work"
  elif [ "${2:-}" = --test-rollback ]; then
    "${COMPOSE:-shen-compose}" --config compose/rollback.shen --output "$work"
  else
    cp shen/posix.shen "$work/"
  fi
  cp shen/posix.shenmod "$work/image.shenmod"
  mkdir -p "$out/KLambda/43.7" "$out/tests"
  cp tests/fib.shen "$out/tests/"
  cp KLambda/43.7/*.kl KLambda/43.7/LICENSE "$out/KLambda/43.7/"
  "${COMPOSE:-shen-compose}" --config compose/memory.shen --output "$out"
  cp LICENSE "$jitdir"/LICENSE*.txt "$out/"
  if [ "${OS:-}" = Windows_NT ]; then
    cp shen/yggdrasil.ps1 "$out/"
    out="$out/ygg-image.exe"
  else
    cp shen/yggdrasil "$out/"
    out="$out/ygg-image"
  fi
fi
if [ "${OS:-}" = Windows_NT ]; then
  (cd "$work" && "$YGGDRASIL_HOST" build image.shenmod --open -o yggdrasil.exe)
  cp "$work/yggdrasil.exe" "$out"
  if [ "$profile" = posix ] && [ "${2:-}" = --single ]; then
    scripts/pack-image.sh "$(dirname "$out")" compose/layers/pack "$work" image.shenmod "$(dirname "$out")/yggdrasil-single.exe" --open
  fi
  exit 0
fi
# Shen/JIT records module search roots in the saved heap. Invoke it
# through a stable relative name without changing the installed tree.
ln -s "$(dirname "$YGGDRASIL_HOST")" "$work/toolchain"
(cd "$work" && ./toolchain/"$(basename "$YGGDRASIL_HOST")" build image.shenmod --open -o yggdrasil)
cp "$work/yggdrasil" "$out"
chmod +x "$out"
if [ "$profile" = posix ] && [ "${2:-}" = --single ]; then
  scripts/pack-image.sh "$(dirname "$out")" compose/layers/pack "$work" image.shenmod "$(dirname "$out")/yggdrasil-single" --open
fi
