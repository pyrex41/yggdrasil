#!/bin/sh
set -eu
out=${1:?usage: build-posix-bundle.sh OUTPUT-DIRECTORY}
case "$out" in /*) ;; *) out="$PWD/$out" ;; esac
mkdir -p "$out"
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
: "${YGGDRASIL_HOST:?set YGGDRASIL_HOST to the pinned Shen/JIT executable}"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT HUP INT TERM
arch=$(uname -m)
case "$arch" in aarch64) arch=arm64 ;; esac
name="yggdrasil-posix-$(uname -s | tr '[:upper:]' '[:lower:]')-$arch"
"$root/scripts/build-image.sh" --posix "$stage/$name"
"$root/scripts/pack-image.sh" "$stage/$name" "$root/compose/layers/pack" "$stage/yggdrasil-single"
mv "$stage/yggdrasil-single" "$stage/$name/"
archive="$out/$name.tar.gz"
# Canonical headers across BSD and GNU systems, including the gzip timestamp.
python3 - "$stage" "$name" "$archive" <<'PYTHON'
import gzip, os, sys, tarfile
stage, name, archive = sys.argv[1:]
os.chdir(stage)

def canonical(info):
    info.uid = info.gid = info.mtime = 0
    info.uname = info.gname = ""
    info.mode = 0o755 if info.isdir() or info.mode & 0o111 else 0o644
    return info

with open(archive, "wb") as target, gzip.GzipFile(filename="", mode="wb", fileobj=target, mtime=0) as stream:
    with tarfile.open(mode="w|", fileobj=stream) as tar:
        tar.add(name, filter=canonical)
PYTHON
(cd "$out" && shasum -a 256 "$(basename "$archive")" > checksums.txt)
printf '%s\n' "$archive"
