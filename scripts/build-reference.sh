#!/bin/sh
# Preserve the original file-based bootstrap for independent host comparisons.
set -eu
dest=${1:?absolute output executable path}
case "$dest" in /*) ;; *) exit 2 ;; esac
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
echo '{"Replace":{"generated/yggdrasil.shen":"yggdrasil.shen"}}' >"$work/reference.json"
go build -trimpath -overlay "$work/reference.json" -o "$dest" .
