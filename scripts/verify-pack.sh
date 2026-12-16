#!/bin/sh
# A malformed release tree must fail during the build, before shipping.
set -eu
app=${1:?POSIX Yggdrasil directory}
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
cp -R "$app" "$tmp/fixture"
cd "$tmp"
mv fixture/yggdrasil-single ./standalone
ln -s LICENSE fixture/linked
mkdir work
ln -s "$(dirname "$YGGDRASIL_HOST")" work/toolchain
cp "$root/shen/posix.shen" work/
cat >work/test.shenmod <<'MODULE'
(shen.module
  (version 1)
  (name test)
  (main ygg.posix-main)
  (requires process/io fs)
  (sources tc- "posix.shen"))
MODULE
if "$root/scripts/pack-image.sh" fixture "$root/compose/layers/pack" "$tmp/work" test.shenmod "$tmp/failed" --open >log 2>&1; then exit 1; fi
test ! -e failed
grep 'unexpected release file kind' log
# Exercise a missing external process through the real standalone entry.
mkdir scratch
rc=0
TMPDIR="$PWD/scratch" ./standalone check fixture/tests/fib.shen --host "$PWD/missing" >log 2>&1 || rc=$?
test "$rc" = 1
test -z "$(ls -A scratch)"
grep -F "operation: spawn" log | grep -F "missing"
