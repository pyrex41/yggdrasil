#!/bin/sh
set -eu
src=${1:?Windows artifact directory}
mkdir .release-windows
for arch in x86_64 arm64; do
  name=yggdrasil-shen-windows-$arch
  cp "$src/$name/$name.zip" .release-windows/
  (cd .release-windows && shasum -b -a 256 "$name.zip") | cmp - "$src/$name/windows-checksums.txt"
  unzip -tq ".release-windows/$name.zip"
  cat "$src/$name/windows-checksums.txt" >>.release-windows/windows-checksums.txt
done
