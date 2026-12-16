#!/bin/sh
# Negative tests use the already-built release tree. Do not edit the input.
set -eu
app=${1:?POSIX Yggdrasil directory}
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
cp -R "$app" "$tmp/fixture"
cd "$tmp"
rm -f fixture/yggdrasil-single fixture/ygg-image
ln -s LICENSE fixture/linked
if "$root/scripts/pack-image.sh" fixture "$root/compose/layers/pack" failed >log 2>&1; then exit 1; fi
test ! -e failed
grep 'unexpected release file kind' log
unlink fixture/linked
# The launcher must surface a spawn failure and clean the private directory.
"$root/scripts/pack-image.sh" fixture "$root/compose/layers/pack" broken
mkdir scratch
if TMPDIR="$PWD/scratch" ./broken kernels >log 2>&1; then exit 1; fi
test -z "$(ls -A scratch)"
grep -Ei 'spawn|not found|no such file' log
