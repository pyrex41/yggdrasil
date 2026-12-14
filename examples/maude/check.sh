#!/bin/sh
set -eu
: "${YGGDRASIL_HOST:?Set YGGDRASIL_HOST to the Shen/JIT executable}"
here=$(CDPATH= cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
cp "$here/branches.shen" "$work/branches.shen"
"${YGGDRASIL:-./ygg}" shake "$work/branches.shen" "$work/out"
original=$work/out/branches.kl
rewritten=$work/rewritten.kl
"${PYTHON:-python3}" "$here/rewrite.py" "$original" "$rewritten"
cat "$rewritten"
for file in "$original" "$rewritten"; do
    "$YGGDRASIL_HOST" eval -l "$file" -e '[(choose true) (choose false)
      (trap-error (choose 42) (/. E rejected))
      (classify -1) (classify 0) (classify 1)
      (reciprocal 0) (reciprocal 2)]' > "$work/result"
    tail -1 "$work/result"
    grep -Fxq '[right left rejected negative nonnegative nonnegative zero 0.5]' "$work/result"
done
