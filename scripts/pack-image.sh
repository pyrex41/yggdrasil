#!/bin/sh
# Final build step in the disposable compiler workspace.
set -eu
root=$(CDPATH='' cd -- "$(dirname "$0")/.." && pwd)
app=$(CDPATH='' cd -- "$1" && pwd)
layer=$(CDPATH='' cd -- "$2" && pwd)
work=$3
module=$4
dest=$5
shift 5
test ! -e "$dest" && test ! -L "$dest" || exit 2
cd "$work"
mkdir inputs
cp "$root/pack/snapshot.shen" .
windows=false
case $(uname -s) in
  Darwin) cp "$root/pack/darwin.shen" self.shen ;;
  Linux) cp "$root/pack/linux.shen" self.shen ;;
  MINGW*|MSYS*) windows=true ;;
  *) exit 2 ;;
esac
if "$windows"; then
  jit=${YGGDRASIL_HOST:?absolute path to Shen/JIT}
  cp "$root/pack/pack.shen" inputs/
  cp "$root/pack/windows/worker.shen" self.shen
  mkdir app
  for path in "$app"/*; do
    case "$path" in *.exe|*.so|*.dll|*.ps1) continue ;; esac
    cp -R "$path" app/
  done
  for lib in fs process; do cp "$app/shen-$lib.so" "shen-$lib.dll"; done
  if ! grep -q 'requires .*json' "$module"; then
    sed 's/(requires /(requires json /' "$module" >worker.shenmod
    module=worker.shenmod
  fi
else
  jit=./toolchain/shen-jit
  if [ -n "${SHEN_JIT_SOURCE:-}" ]; then
    sh "$root/pack/linked/build.sh" "$SHEN_JIT_SOURCE" linked-toolchain >&2
    jit=./linked-toolchain/shen-jit
  fi
  cat "$root/pack/posix-ffi.shen" "$root/pack/pack.shen" >inputs/pack.shen
  for lib in fs process; do ln -s "$app/shen-$lib.so" "shen-$lib.so"; done
  ln -s "$app" app
fi
tr -d '\r' <"$module" >module.lf
tr -d '\r' <"$layer/files" >files.lf
sed -e 's/(main [^)]*)/(main pack.main)/' \
    -e 's/"))$/" "snapshot.shen" "pack.shen" "self.shen"))/' module.lf >pack.shenmod
test "$(grep -Fc '(main ' pack.shenmod)" = 1
grep -Fq '(main pack.main)' pack.shenmod
grep -Fq '"snapshot.shen" "pack.shen" "self.shen"))' pack.shenmod
(
  set -- --source inputs --file pack.shen
  while IFS= read -r file; do
    case "$file" in ""|*/*|-*) exit 2 ;; esac
    cp "$file" inputs/
    set -- "$@" --file "$file"
  done <files.lf
  set -- "$@" --layer "$layer"
  if "$windows"; then
    set -- "$@" --layer "$root/pack/windows/layer"
  elif [ -n "${SHEN_JIT_SOURCE:-}" ]; then
    set -- "$@" --layer "$root/pack/linked/layer"
  fi
  "${COMPOSE:-shen-compose}" "$@" --output .
)
if "$windows"; then
  "$jit" build pack.shenmod "$@" -o worker.exe
  cp "$root/pack/windows/outer.shen" "$root/pack/windows/outer.shenmod" .
  "$jit" build outer.shenmod --closed --keep fs.c-random-win --keep fs.c-wmkdir \
    --keep fs.c-rmdir --keep fs.c-unlink -o standalone.exe
  cp standalone.exe "$dest"
else
  "$jit" build pack.shenmod "$@" -o packed
  cp packed "$dest"
fi
chmod +x "$dest"
