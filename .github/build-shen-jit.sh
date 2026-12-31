#!/bin/sh
# Builds a Shen/JIT release in DIR: DIR/build/shen-jit is the stage-1 host, and
# DIR is what the jit target's builder reads.  Without VERSION it builds the pin
# in shen-jit.ref; with one, that release as versions.json records it.
#
#   sh .github/build-shen-jit.sh DIR [VERSION]
set -eu
here=$(dirname "$0")
version=${2:-$(sed -n 's/^version=//p' "$here/shen-jit.ref")}
commit=$(python3 -c 'import json, sys
print(json.load(open(sys.argv[1]))["hosts"]["shen-jit"]["releases"][sys.argv[2]]["commit"])' "$here/../versions.json" "$version")
sha256=$(python3 -c 'import json, sys
print(json.load(open(sys.argv[1]))["hosts"]["shen-jit"]["releases"][sys.argv[2]].get("sha256", ""))' "$here/../versions.json" "$version")
if [ -n "$sha256" ]; then
    case "$sha256" in
        *[!0-9a-f]*|"") echo "build-shen-jit: bad sha256 for $version" >&2; exit 1 ;;
    esac
    [ "${#sha256}" -eq 64 ] || { echo "build-shen-jit: bad sha256 for $version" >&2; exit 1; }
    name=shen-jit-$version.tar.gz
    mkdir -p "$1"
    curl -fsSL --retry 3 -o "$1/$name" "https://github.com/tizoc/shen-jit/releases/download/v$version/$name"
    echo "$sha256  $1/$name" | { command -v sha256sum > /dev/null && sha256sum -c - || shasum -a 256 -c -; }
    tar -C "$1" --strip-components=1 -xzf "$1/$name"
    rm "$1/$name"
    # v0.24 ships generated code, but still needs its pinned compiler seed.
    if [ "$version" = 0.24 ]; then
        make -C "$1" deps-seed
    fi
else
    git clone https://github.com/tizoc/shen-jit.git "$1"
    # The pinned THORN commit lives on a pull request outside upstream branches.
    if ! git -C "$1" cat-file -e "$commit^{commit}" 2>/dev/null; then
        git -C "$1" fetch --depth=1 https://github.com/pyrex41/shen-jit.git "$commit"
    fi
    git -C "$1" checkout --detach "$commit"
    make -C "$1" deps
fi
make -C "$1"
"$1/build/shen-jit" --version
