#!/bin/sh
# Stage 1 only. Run stock Shen, then inspect both exports. The host already
# has a sealed kernel, so loading emitted defuns into it is not a target test.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
host=${1:?usage: sh scripts/smoke-jit-024.sh /path/to/shen-jit}
host=$(cd "$(dirname "$host")" && pwd)/$(basename "$host")
"$host" --version | grep -F '43.9 (port ("native" "0.24") implementation ("shen-jit" "0.24"))'
test -s "$root/KLambda/43.9/init.kl" || {
    echo 'Run sh scripts/sync-kernel.sh to install kernel 43.9.' >&2
    exit 1
}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
mkdir KLambda tests
cp -R "$root/KLambda/43.9" KLambda/
cp "$root/yggdrasil.shen" "$root/versions.json" "$root/shen/catalog.shen" .
"$host" eval -m json -l catalog.shen >/dev/null
cmp kernels.txt "$root/generated/kernels.txt"

for f in fib prolog metaeval; do
    cp "$root/tests/$f.shen" tests/
    "$host" script "tests/$f.shen" >"$f.stock"
    cmp "$f.stock" "$root/tests/$f.expected"
    for kind in full slice; do
        out=$f-$kind
        mkdir "$out"
        entry=yggdrasil.shake
        need=false
        if [ "$kind" = full ]; then entry=yggdrasil.shake-full; fi
        if [ "$kind" = full ] || [ "$f" = metaeval ]; then need=true; fi
        "$host" eval -q -l yggdrasil.shen -e "($entry [\"tests/$f.shen\"] \"$out\")"
        manifest=$out/yggdrasil.manifest.txt
        for field in kernel-version=43.9 kernel=kernel.kl init=shen.initialise \
                     "user=$f.kl" "needs-eval=$need" init-order=checked; do
            grep -Fxq "$field" "$manifest"
        done
        test -s "$out/$f.kl"
        awk '$1 == "(defun" {print $2}' "$out/kernel.kl" >"$out/names"
        grep -Fxq shen.initialise "$out/names"
        LC_ALL=C sort -u "$out/names" >"$out/sorted"
    done
    grep -Fxq shaken=false "$f-full/yggdrasil.manifest.txt"
    cmp "$f-full/$f.kl" "$f-slice/$f.kl"
    LC_ALL=C comm -23 "$f-slice/sorted" "$f-full/sorted" >"$f.extra"
    test ! -s "$f.extra"
    full=$(wc -l <"$f-full/sorted")
    slice=$(wc -l <"$f-slice/sorted")
    test "$slice" -lt "$full"
    printf '%s stock=golden kernel-defuns full=%d slice=%d\n' "$f" "$full" "$slice"
done
