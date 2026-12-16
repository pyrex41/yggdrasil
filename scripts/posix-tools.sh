#!/bin/sh
# Provision a private build host. Never copy the compiler into the application.
set -eu
out=${1:?new absolute output directory}
target=${2:?target}
case "$out" in /*) ;; *) exit 2 ;; esac
mkdir "$out"
field() { awk -F '"' -v key="$1" '$1 == key " = " { print $2 }' compose/tool.lock; }
fetch() {
  url=$1
  hash=$2
  dest=$3
  test -n "$hash"
  curl -fsSL --retry 2 --max-time 90 "$url" -o "$out/download.tar.gz"
  (cd "$out" && echo "$hash  download.tar.gz" | shasum -a 256 -c -)
  mkdir "$out/$dest"
  tar -xzf "$out/download.tar.gz" --strip-components=1 -C "$out/$dest"
  if [ "$dest" = jit ] && [ "$target" = macos-x86_64 ]; then
    mv "$out/download.tar.gz" "$out/jit-source.tar.gz"
  else
    unlink "$out/download.tar.gz"
  fi
}
release() {
  fetch "https://github.com/tizoc/$1/releases/download/v$2/$1-$2$3.tar.gz" "$4" "$5"
}
jit=$(field jit_version)
case "$target" in
  macos-x86_64)
    # 0.16 is the runtime for both applications. The composer needs the
    # source position reader introduced in the newer bootstrap host.
    compiler=$(field composer_jit_version)
    release shen-jit "$jit" "" "$(field jit_source_sha256)" jit
    release shen-jit "$compiler" "" "$(field composer_jit_source_sha256)" compiler
    fetch "https://codeload.github.com/tizoc/shen-compose/tar.gz/$(field composer_commit)" "$(field composer_source_sha256)" compose
    make -C "$out/compiler" -j2 release
    make -C "$out/compose" SHEN_JIT="$out/compiler/build/shen-jit"
    cp "$out/compose/build/shen-compose" "$out/compose/"
    make -C "$out/jit" -j2 release
    (cd "$out/jit"
     cp build/shen-jit .
     cp LICENSE LICENSE.txt
     for lib in sljit xxhash; do cp "vendor/$lib/LICENSE" "LICENSE-$lib.txt"; done)
    ;;
  linux-x86_64|linux-arm64|macos-arm64)
    case "$target" in linux-*) suffix=-static ;; *) suffix= ;; esac
    key=$(printf '%s' "$target" | tr - _)
    curl -fsSL --retry 2 --max-time 90 \
      "https://github.com/tizoc/shen-jit/releases/download/v$jit/shen-jit-$jit.tar.gz" -o "$out/jit-source.tar.gz"
    source_hash=$(field jit_source_sha256)
    (cd "$out" && echo "$source_hash  jit-source.tar.gz" | shasum -a 256 -c -)
    release shen-jit "$jit" "-$target" "$(field "jit_${key}_sha256")" jit
    key=$(printf '%s' "$target$suffix" | tr - _)
    release shen-compose "$(field version)" "-$target$suffix" "$(field "${key}_sha256")" compose
    ;;
  *) echo "Unknown target $target" >&2; exit 2 ;;
esac
