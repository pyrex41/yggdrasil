#!/bin/sh
# Run from the current project root, using a fresh absolute staging path.
set -eu
out=${1:?fresh absolute directory}
builder=${2:?absolute path to a built 0.24 tree}
case "$out" in /*) ;; *) exit 2;; esac
mkdir "$out"
(cd research/original && shasum -a 256 -c SHA256SUMS)
unzip -q research/original/Yggdrasil-yg2-replay.zip -d "$out"
audit=$out/Yggdrasil-yg2-replay
scope=$PWD/research/scope.sh
mkdir "$out/tree"
tar xzf research/original/tree.tar.gz -C "$out/tree"
python3 research/check.py
for phase in before after; do
  (
    if [ "$phase" = before ]; then cd "$out/tree"; fi
    dest=$out/$phase
    mkdir "$dest"
    go build -o "$dest/yg" .
    "$YGGDRASIL_HOST" eval -l verification/shen/kernel.shen -e "(load \"$audit/probes/closed-beta.shen\")" >"$dest/beta.log"
    sh scripts/observer-images.sh "$builder" "$dest/ordinary"
    YGGDRASIL_STRICT_CLI="$dest/yg" sh scripts/observer-images.sh "$builder" "$dest/strict"
    python3 -B "$audit/replay.py" "$PWD" "$builder" "$dest/yg" "$dest/extra"
    sh "$scope" "$dest/yg" "$audit" "$dest/scope" >"$dest/scope.txt"
  )
done
for phase in before after; do
  dest=$out/$phase
  expected=research/mac/$phase
  cmp "$dest/scope.txt" "$expected/scope.txt"
  for kind in ordinary strict; do
    for result in results fixed-results; do
      cmp "$dest/$kind/$result.json" "$expected/$kind-$result.json"
    done
  done
  for result in fixed paired probes; do
    cmp "$dest/extra/$result.json" "$expected/$result.json"
  done
  grep 'closed equation accepted' "$dest/beta.log" >"$dest/projections"
  grep 'closed equation accepted' "research/mac/beta-$phase.log" >"$dest/expected"
  cmp "$dest/expected" "$dest/projections"
done
