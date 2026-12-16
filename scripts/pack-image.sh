#!/bin/sh
# Pack a trusted, already built POSIX tree. Use its own upstream adapters
# during the snapshot. The output must be new and outside that tree.
set -eu
unset SHEN_JIT_PATH SHEN_JIT_IMAGE
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
app=$(CDPATH= cd -- "${1:?application directory}" && pwd)
layer=$(CDPATH= cd -- "${2:?composition layer}" && pwd)
dest=${3:?new executable}
test ! -e "$dest" && test ! -L "$dest" || exit 2
jit=${YGGDRASIL_HOST:?absolute path to Shen/JIT 0.16}
"$jit" --version | grep -F '43.7 (port ("native" "0.16")' >/dev/null
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
ln -s "$app" "$tmp/app"
ln -s "$(dirname "$jit")" "$tmp/toolchain"
for lib in fs process; do ln -s "$app/shen-$lib.so" "$tmp/shen-$lib.so"; done
cp "$root/pack/pack.shenmod" "$tmp/"
"${COMPOSE:-shen-compose}" --source "$root/pack" --file pack.shen --layer "$layer" --output "$tmp"
(
  cd "$tmp"
  set -- --closed
  for source in fs process/process; do
    names=$(awk '/^\(define-foreign(-procedure)? / {print $2}' "toolchain/lib/$source.shen")
    test -n "$names"
    for name in $names; do set -- "$@" --keep "${source%%/*}.$name"; done
  done
  ./toolchain/shen-jit build pack.shenmod "$@" -o packed
)
cp "$tmp/packed" "$dest"
chmod +x "$dest"
