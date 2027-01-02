#!/bin/sh
# Prove the theorem in ANVIL's HOL kernel, then check real slices against it.
# About a minute on four cores.
# usage: check.sh ANVIL YGGDRASIL NEW_DIRECTORY
# ANVIL is a checkout of github.com/pyrex41/ANVIL with its dependencies built.
set -eu
[ $# = 3 ] || { sed -n '4,5p' "$0" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
anvil=$(cd "$1" && pwd) ygg=$2 out=$3
mkdir "$out" "$out/slices" "$out/terms"
for p in fib hello init-order-ok joy-sum parity partial stdin-sum typed-unsigned; do
    "$ygg" shake --closed "$root/tests/$p.shen" "$out/slices/$p" >/dev/null
done
for p in "$root"/tests/closed/accept-*.shen; do
    "$ygg" shake --closed "$p" "$out/slices/$(basename "$p" .shen)" >/dev/null
done
python3 "$here/programs.py" "$root/KLambda/43.9" "$out/terms" "$out"/slices/*

# run LOG FILE...: load the proof and then the files
run() {
    log=$1; shift
    set -- "$here/model.shen" "$here/proof.shen" "$here/strings.shen" \
        "$out/terms/names.shen" "$here/check.shen" "$here/derive.shen" "$@" "$here/audit.shen"
    for f in data datatype inductive theory tactics kernel; do
        set -- "$anvil/tools/hol-$f.shen" "$@"
    done
    for f in "$@"; do set -- "$@" -l "$f"; shift; done
    "$anvil/.deps/jit/shen-jit-stlib" eval "$@" </dev/null >"$out/$log.log" 2>&1 &&
        grep -q '^AXIOMS' "$out/$log.log" || { echo "failed: see $out/$log.log" >&2; return 1; }
}
part() { for f in "$out"/terms/p-*.shen; do echo "$f"; done | awk "NR % 4 == $1"; }

pids=
run example "$out/terms/p-hello.shen" "$here/example.shen" \
    "$out/terms/p-partial.shen" "$here/refused.shen" & pids="$pids $!"
for i in 0 1 2 3; do
    # shellcheck disable=SC2046
    run "programs$i" $(part $i) & pids="$pids $!"
done
ok=0
for p in $pids; do wait "$p" || ok=1; done
[ $ok = 0 ] || exit 1
grep -h '^REFUSED\|^RUNS\|^AXIOMS' "$out/example.log"
want=$(ls "$out/slices" | wc -l)
got=$(cat "$out"/programs?.log | grep -c '^CHECKED')
[ "$got" = "$want" ] || { echo "checked $got of $want programs" >&2; exit 1; }
echo "CHECKED $((got)) programs"
