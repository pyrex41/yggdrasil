#!/bin/sh
# Consume the two verified workflow artifacts, with separate checksum files.
set -eu
src=${1:?directory of downloaded POSIX artifacts}
mkdir .release-posix
for target in linux-x86_64 macos-arm64; do
  dir="$src/yggdrasil-posix-$target"
  case "$target" in
    macos-arm64) archive=yggdrasil-posix-darwin-arm64.tar.gz ;;
    *) archive=yggdrasil-posix-$target.tar.gz ;;
  esac
  test -s "$dir/$archive"
  (cd "$dir" && shasum -a 256 "$archive" | cmp - checksums.txt)
  cp "$dir/$archive" .release-posix/
done
(cd .release-posix && shasum -a 256 ./*.tar.gz >posix-checksums.txt)
