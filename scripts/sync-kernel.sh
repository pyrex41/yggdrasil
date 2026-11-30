#!/bin/sh
# Refreshes KLambda/<version>/ for every kernel in versions.json from its
# Shen-Language/shen-sources release, checked by hash.  KLambda/PROVENANCE.md
# says what is vendored and why.  Needs curl, tar and python3.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
python3 -c '
import json, sys
for v, k in json.load(open(sys.argv[1]))["kernels"].items():
    print(v, k["tag"], k["sha256"])
' "$ROOT/versions.json" > "$WORK/kernels"
while read -r VERSION TAG SHA256; do
    curl -fsSL --retry 3 -o "$WORK/k.tar.gz" \
        "https://github.com/Shen-Language/shen-sources/releases/download/$TAG/ShenOSKernel-$VERSION.tar.gz"
    echo "$SHA256  $WORK/k.tar.gz" | { command -v sha256sum > /dev/null && sha256sum -c - || shasum -a 256 -c -; }
    tar -C "$WORK" -xzf "$WORK/k.tar.gz"
    mkdir -p "$ROOT/KLambda/$VERSION"
    for f in toplevel core sys dict sequent yacc reader prolog track load writer macros declarations types t-star init; do
        cp "$WORK/ShenOSKernel-$VERSION/klambda/$f.kl" "$ROOT/KLambda/$VERSION/$f.kl"
    done
    cp "$WORK/ShenOSKernel-$VERSION/LICENSE.txt" "$ROOT/KLambda/$VERSION/LICENSE"
done < "$WORK/kernels"
