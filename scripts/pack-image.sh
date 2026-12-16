#!/bin/sh
# Final build step in a disposable source directory, after building the
# ordinary image. Compile the same application with a new Shen entry point.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
app=$(CDPATH= cd -- "$1" && pwd)
layer=$(CDPATH= cd -- "$2" && pwd)
work=$3
module=$4
dest=$5
shift 5
test ! -e "$dest" && test ! -L "$dest" || exit 2
cd "$work"
mkdir inputs
cp "$root/pack/pack.shen" inputs/
cp "$root/pack/snapshot.shen" .
case $(uname -s) in
  Darwin) cp "$root/pack/darwin.shen" self.shen ;;
  Linux) cp "$root/pack/linux.shen" self.shen ;;
  *) exit 2 ;;
esac
for lib in fs process; do ln -s "$app/shen-$lib.so" "shen-$lib.so"; done
ln -s "$app" app
# Keep the existing module's dependencies, sources and order.
sed -e 's/(main [^)]*)/(main pack.main)/' \
    -e 's/"))$/" "snapshot.shen" "pack.shen" "self.shen"))/' "$module" >pack.shenmod
test "$(grep -Fc '(main ' pack.shenmod)" = 1
grep -Fq '(main pack.main)' pack.shenmod
grep -Fq '"snapshot.shen" "pack.shen" "self.shen"))' pack.shenmod
(
  set -- --source inputs --file pack.shen
  while IFS= read -r file; do
    case "$file" in ""|*/*|-*) exit 2 ;; esac
    cp "$file" inputs/
    set -- "$@" --file "$file"
  done <"$layer/files"
  "${COMPOSE:-shen-compose}" "$@" --layer "$layer" --output .
)
./toolchain/shen-jit build pack.shenmod "$@" -o packed
cp packed "$dest"
chmod +x "$dest"
