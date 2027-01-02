#!/bin/sh
# Prove the theorem, then check real slices against it. About two minutes.
# usage: check.sh HOLMAKE YGGDRASIL NEW_DIRECTORY
# HOLMAKE is bin/Holmake of a built HOL4 Kananaskis-14.
set -eu
[ $# = 3 ] || { sed -n '3,4p' "$0" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
holmake=$1 ygg=$2 out=$3
mkdir "$out" "$out/slices" "$out/hol"
for p in fib hello init-order-ok joy-sum parity partial stdin-sum typed-unsigned; do
    "$ygg" shake --closed "$root/tests/$p.shen" "$out/slices/$p" >/dev/null
done
for p in "$root"/tests/closed/accept-*.shen; do
    "$ygg" shake --closed "$p" "$out/slices/$(basename "$p" .shen)" >/dev/null
done
cp "$here"/*Script.sml "$out/hol/"
python3 "$here/programs.py" "$root/KLambda/43.9" "$out/hol" 4 "$out"/slices/*
cd "$out/hol"
"$holmake" -j4 closedExampleTheory.uo
grep CHECKED .hollogs/closedExampleTheory
