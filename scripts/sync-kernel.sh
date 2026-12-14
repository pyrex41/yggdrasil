#!/bin/sh
# Writes KLambda/<version>/ for every kernel in versions.json from its
# Shen-Language/shen-sources release, checked by SHA-256.  The kernel is not
# vendored in git; go:embed needs these files before `go build` / `go test`.
# KLambda/PROVENANCE.md says what is fetched and why.
#
#   sh scripts/sync-kernel.sh                 download, verify, extract
#   sh scripts/sync-kernel.sh VERSION=DIR...  copy from an unpacked, already
#                                             verified ShenOSKernel tree (Nix)
#
# A kernel whose KLambda/<version>/.sha256 already names the pinned hash is left
# alone, and KLambda/<dir>/ for versions no longer in versions.json is removed.
# Needs jq; downloading also needs curl, tar and sha256sum or shasum.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
FILES="toplevel core sys dict sequent yacc reader prolog track load writer macros declarations types t-star init"

jq -r '.kernels | to_entries[] | "\(.key) \(.value.tag) \(.value.sha256)"' "$ROOT/versions.json" > "$WORK/kernels.raw"
# Native jq on Windows writes CRLF. Keep the checksum field free of CR.
tr -d '\r' < "$WORK/kernels.raw" > "$WORK/kernels"

for d in "$ROOT"/KLambda/*/; do
    [ -d "$d" ] || continue
    v=$(basename "$d")
    if ! grep -q "^$v " "$WORK/kernels"; then
        echo "sync-kernel: removing KLambda/$v (not in versions.json)"
        rm -rf "$d"
    fi
done

while read -r VERSION TAG SHA256; do
    DEST="$ROOT/KLambda/$VERSION"
    if [ -f "$DEST/.sha256" ] && [ "$(cat "$DEST/.sha256")" = "$SHA256" ]; then
        continue
    fi
    SRC=""
    for arg in "$@"; do
        case "$arg" in "$VERSION="*) SRC=${arg#*=} ;; esac
    done
    if [ -z "$SRC" ]; then
        curl -fsSL --retry 3 -o "$WORK/k.tar.gz" \
            "https://github.com/Shen-Language/shen-sources/releases/download/$TAG/ShenOSKernel-$VERSION.tar.gz"
        echo "$SHA256  $WORK/k.tar.gz" | { command -v sha256sum > /dev/null && sha256sum -c - || shasum -a 256 -c -; }
        tar -C "$WORK" -xzf "$WORK/k.tar.gz"
        SRC="$WORK/ShenOSKernel-$VERSION"
    fi
    rm -rf "$DEST"
    mkdir -p "$DEST"
    for f in $FILES; do
        cp "$SRC/klambda/$f.kl" "$DEST/$f.kl"
    done
    cp "$SRC/LICENSE.txt" "$DEST/LICENSE"
    chmod -R u+w "$DEST"
    printf '%s' "$SHA256" > "$DEST/.sha256"
    echo "sync-kernel: KLambda/$VERSION from $TAG ($SHA256)"
done < "$WORK/kernels"
