#!/bin/sh
# Supply the disposable source tree from build-shen-jit.sh and a fresh results directory.
set -eu
builder=${1:?supply the v0.24 source build}
out=${2:?supply a new output directory}
"$YGGDRASIL_HOST" --version | grep -F '43.9 (port ("native" "0.24")'
"$builder/build/shen-jit" --version | grep -F '43.9 (port ("native" "0.24")'
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL --max-time 90 --retry 2 -o "$tmp/kernel" \
    https://github.com/Shen-Language/shen-sources/releases/download/shen-43.9/ShenOSKernel-43.9.tar.gz
echo "$(jq -r '.kernels["43.9"].sha256' versions.json)  $tmp/kernel" | shasum -a 256 -c -
mkdir "$tmp/source"
tar -xzf "$tmp/kernel" -C "$tmp/source" --strip-components=1
make -C "$builder" KERNEL_EXTENSIONS="$tmp/source/extensions" SHEN0_HOST="$YGGDRASIL_HOST" \
    build/tools/lower.shen build/tools/namespaces.shen
python3 -B experiments/observers/standalone.py "$builder" "$out"
