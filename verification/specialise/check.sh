#!/bin/bash
# Prove that functions specialised by ANVIL do what the originals do.
# It also gives the checker wrong results, which it has to refuse.
# usage: check.sh ANVIL NEW_DIRECTORY
# ANVIL is a checkout of github.com/pyrex41/ANVIL with build/anvil built.
set -eu
[ $# = 2 ] || { sed -n '4,5p' "$0" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
anvil=$(cd "$1" && pwd)
mkdir "$2"
out=$(cd "$2" && pwd)

forge() { # BUNDLE SOURCE ENTRY FUNCTION...
    bundle=$out/$1 source=$2 entry=$3
    shift 3
    mkdir "$bundle"
    (cd "$anvil" && ./build/anvil forge --buri-bundle "$bundle" "$source" -e "$entry" \
        -o "$bundle/program" "$@") >"$bundle/forge.log" 2>&1 ||
        { echo "forge failed: see $bundle/forge.log" >&2; exit 1; }
}
forge futamura "$anvil/examples/futamura.shen" app-main fast-pipeline run-loop
forge examples "$here/examples.shen" main \
    price-band cubic total greet by-cond dots sevens both

translate() { # LABEL BUNDLE FUNCTION
    python3 "$here/bundle.py" "$out/$2" "$3" >"$out/$1.shen"
}
wrong() { # LABEL BUNDLE FUNCTION SED_COMMAND [FILE]: change the new code, or FILE
    file=${5:-residual.kl}
    mkdir "$out/$1"
    cp "$out/$2"/*.kl "$out/$1/"
    sed "$4" "$out/$2/$file" >"$out/$1/$file"
    ! cmp -s "$out/$2/$file" "$out/$1/$file" || { echo "$1 changes nothing" >&2; exit 1; }
    translate "$1" "$1" "$3"
}
right="fast-pipeline run-loop price-band cubic total greet by-cond dots sevens both"
for f in $right; do
    case $f in
        fast-pipeline | run-loop) translate "$f" futamura "$f" ;;
        *) translate "$f" examples "$f" ;;
    esac
done
# What ANVIL used to make of by-cond: the test is gone, and so is its output.
wrong drops-output examples by-cond 's/(defun by-cond .*/(defun by-cond (V0) 1)/'
wrong reorders-output examples greet 's/(show-byte 72)/(show-byte 0)/; s/(show-byte 105)/(show-byte 72)/; s/(show-byte 0)/(show-byte 105)/'
wrong wrong-number examples price-band 's/(> V0 50) 2/(> V0 50) 3/'
wrong wrong-sum examples total 's/15/16/'
wrong swaps-arguments futamura fast-pipeline 's/(+ 5 V1)/(+ V1 5)/'
wrong calls-itself examples price-band 's/(defun price-band .*/(defun price-band (V0) (price-band V0))/'
# The same with loops.
wrong loop-wrong-step futamura run-loop 's/(+ V0 3)/(+ V0 4)/'
wrong loop-wrong-end futamura run-loop 's/(+ V0 2)/(+ V0 1)/'
wrong loop-wrong-start futamura run-loop 's/ 13 / 12 /'
wrong loop-no-output examples dots '/^(defun repeated_spec/s/(do (show-byte 46) \((+ V1 2)\))/\1/'
wrong loop-other-order futamura run-loop 's/(exec-loop_spec\([0-9]*\) (+ V0 3) (- V1 1))/(let V2 (- V1 1) (exec-loop_spec\1 (+ V0 3) V2))/'
wrong loop-no-end examples sevens 's/^(defun scaled_spec\([0-9]*\) (V0) (if (= V0 0) 0 (+ 7 .*/(defun scaled_spec\1 (V0) (scaled_spec\1 V0))/'
wrong loop-wrong-claim futamura run-loop '/(sim/s/(cons 3 ())/(cons 4 ())/' cert.kl
same="drops-output reorders-output wrong-number wrong-sum swaps-arguments loop-wrong-step
loop-wrong-end loop-wrong-start loop-no-output loop-other-order"
either="calls-itself loop-no-end loop-wrong-claim"

prove() { # LABEL: load the proof and one translated function
    set -- "$1" "$here/answer.shen" "$here/replace.shen" \
        "$here/run.shen" "$here/match.shen" "$here/check.shen" "$out/$1.shen"
    label=$1
    shift
    [ "$label" != example ] || set -- "$@" "$here/audit.shen"
    load=()
    for f in kernel tactics theory inductive datatype data; do load+=(-l "$anvil/tools/hol-$f.shen"); done
    for f in model proof strings; do load+=(-l "$here/../closed/anvil/$f.shen"); done
    for f in "$@"; do load+=(-l "$f"); done
    "$anvil/.deps/jit/shen-jit-stlib" eval "${load[@]}" </dev/null >"$out/$label.log" 2>&1 || true
}
export -f prove
export here anvil out
cp "$here/example.shen" "$out/example.shen"
# shellcheck disable=SC2086
printf '%s\n' example $right $same $either | xargs -P 4 -I{} bash -c 'prove {}'

bad=0
expect() { # LABEL PATTERN
    grep -a -q "$2" "$out/$1.log" || { echo "$1: expected '$2', see $out/$1.log" >&2; bad=1; }
}
expect example '^AXIOMS'
grep -a '^ASSUMPTIONS\|^AXIOMS' "$out/example.log" | sort -u || true
for f in $right; do
    expect "$f" "^SPECIALISED $f\\( with\\|\$\\)"
    grep -a '^SPECIALISED\|^  assumes' "$out/$f.log" || true
done
refused() { # LABEL PATTERN
    ! grep -a -q '^SPECIALISED' "$out/$1.log" || { echo "$1 was accepted" >&2; bad=1; }
    expect "$1" "$2"
    echo "REFUSED $1"
}
for f in $same; do refused "$f" 'not shown to be the same'; done
for f in $either; do refused "$f" 'not shown to be the same\|this may not end'; done
[ $bad = 0 ] || exit 1
echo "CHECKED $(echo $right | wc -w) functions"
