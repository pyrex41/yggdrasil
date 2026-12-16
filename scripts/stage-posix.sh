#!/bin/sh
# Consume the verified workflow artifacts, with separate checksum files.
set -eu
src=${1:?directory of downloaded POSIX artifacts}
stage=$(mktemp -d ./.posix-stage.XXXXXX)
cleanup_stage() {
  if [ -d "$stage" ]; then
    find "$stage" -type f -delete
    rmdir "$stage"
  fi
}
trap cleanup_stage EXIT HUP INT TERM
for target in linux-x86_64 linux-arm64 macos-arm64 macos-x86_64; do
  dir="$src/yggdrasil-posix-$target"
  case "$target" in
    macos-*) archive=yggdrasil-posix-darwin-${target#macos-}.tar.gz ;;
    *) archive=yggdrasil-posix-$target.tar.gz ;;
  esac
  test -s "$dir/$archive"
  (cd "$dir" && shasum -a 256 "$archive" | cmp - checksums.txt)
  tar -tzf "$dir/$archive" >"$stage/list"
  for file in LICENSE yggdrasil-single yggdrasil ygg-image shen-fs.so shen-process.so; do
    grep -Fxq "${archive%.tar.gz}/$file" "$stage/list"
  done
  unlink "$stage/list"
  cp "$dir/$archive" "$stage/"
done
(cd "$stage" && shasum -a 256 ./*.tar.gz >posix-checksums.txt)
if [ -d .release-posix ]; then
  diff -r "$stage" .release-posix
else
  mv "$stage" .release-posix
fi
