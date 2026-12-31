#!/bin/sh
set -eu
cli=$1
audit=$2
out=$3
mkdir "$out"
for src in experiments/observers/*.shen tests/fib.shen tests/hello.shen tests/prolog.shen tests/read-data.shen tests/metaeval.shen tests/computed-call.shen "$audit"/probes/escape.shen; do
  test -f "$src"
  name=$(basename "$src" .shen)
  if "$cli" shake --strict "$src" "$out/$name" >"$out/log" 2>&1; then
    "$cli" verify "$out/$name" > /dev/null
    echo "$name checked"
  else
    test ! -e "$out/$name"
    grep -q "unsupported" "$out/log"
    echo "$name refused $(head -1 "$out/log")"
  fi
done
