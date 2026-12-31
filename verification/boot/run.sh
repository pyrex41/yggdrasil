#!/bin/sh
# Use a fresh absolute work directory, and a prepared 0.24 observer builder.
set -eu
cd "$(dirname "$0")/../.."
: "${YGGDRASIL_HOST:?set absolute path to 0.24}"
: "${HOLMAKE:?set absolute path to K14 Holmake}"
work=${1:?fresh absolute directory}
builder=${2:?prepared 0.24 builder}
case "$work" in /*) ;; *) exit 2 ;; esac
mkdir "$work"
go build -o "$work/yg" .
python3 -B verification/boot/inventory.py "$work/yg" >"$work/controls.json"
cmp verification/boot/controls.json "$work/controls.json"
python3 -B verification/boot/audit.py "$work/yg" "$work/audit"
python3 -B verification/boot/images.py "$work/audit" "$builder" >"$work/images.json"
