#!/usr/bin/env bash
# Source from a Git Bash packaging step in the application checkout.
# The composer runs at build time. The target runtime and DLLs must be
# native to the selected architecture.
: "${tools:?build workspace}" "${arch:?target architecture}"
field() { awk -F '"' -v key="$1" '$1 == key " = " { print $2 }' compose/tool.lock; }
fetch_windows() {
  local file="$1-$2-windows-x86_64.zip"
  curl -fsSL --retry 2 --max-time 90 "https://github.com/tizoc/$1/releases/download/v$2/$file" -o "$tools/$file"
  (cd "$tools" && echo "$3  $file" | sha256sum -c - && python -m zipfile -e "$file" .)
}
fetch_windows shen-compose "$(field version)" "$(field windows_x86_64_sha256)"
COMPOSE="$tools/shen-compose-$(field version)-windows-x86_64/shen-compose.exe"
export COMPOSE
v=$(field jit_version)
case "$arch" in
  x86_64)
    fetch_windows shen-jit "$v" "$(field jit_windows_x86_64_sha256)"
    jit="$tools/shen-jit-$v-windows-x86_64/shen-jit.exe"
    export CC=gcc
    gcc -dumpmachine | grep x86_64-w64-mingw32
    ;;
  arm64)
    src="$tools/source"
    mkdir "$src"
    curl -fsSL --retry 2 --max-time 120 "https://github.com/tizoc/shen-jit/releases/download/v$v/shen-jit-$v.tar.gz" -o "$tools/source.tar.gz"
    echo "$(field jit_source_sha256)  $tools/source.tar.gz" | sha256sum -c -
    tar -xzf "$tools/source.tar.gz" --strip-components=1 -C "$src"
    version=$(field llvm_mingw_version)
    compiler=llvm-mingw-$version-ucrt-aarch64
    curl -fsSL --retry 2 --max-time 180 "https://github.com/mstorsjo/llvm-mingw/releases/download/$version/$compiler.zip" -o "$tools/cc.zip"
    checksum=$(field llvm_mingw_arm64_sha256)
    (cd "$tools" && echo "$checksum  cc.zip" | sha256sum -c - && python -m zipfile -e cc.zip .)
    export PATH="$tools/$compiler/bin:$PATH:/c/msys64/usr/bin"
    export CC=aarch64-w64-mingw32-clang
    "$CC" -dumpmachine | grep aarch64
    (cd "$src" || exit 1
     make -j2 release LDLIBS="-static -lm -lpthread -Wl,--stack,8388608,--no-insert-timestamp"
     cp build/shen-jit.exe .
     cp LICENSE LICENSE.txt
     for lib in sljit xxhash; do cp "vendor/$lib/LICENSE" "LICENSE-$lib.txt"; done)
    jit="$src/shen-jit.exe"
    ;;
  *) exit 2 ;;
esac
"$jit" --version
