#!/bin/sh
# Build with only shen-compose, Shen/JIT and the release kernel snapshot.
set -eu
out=${1:?output executable path}
case "$out" in /*) ;; *) out="$PWD/$out" ;; esac
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
: "${YGGDRASIL_HOST:?absolute path to Shen/JIT 0.16}"
"$YGGDRASIL_HOST" --version | grep -F '43.7 (port ("native" "0.16")' >/dev/null
"${COMPOSE:-shen-compose}" --config compose/image.shen --output "$work"
cp -R generated/kernels.txt KLambda shen/cli.shen shen/image.shen shen/image.shenmod "$work"
(cd "$work" && "$YGGDRASIL_HOST" build image.shenmod --open -o yggdrasil)
cp "$work/yggdrasil" "$out"
chmod +x "$out"
