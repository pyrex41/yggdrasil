#!/bin/sh
set -eu
archive=${1:?usage: verify-posix-bundle.sh ARCHIVE}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
name=$(basename "$archive")
(cd "$(dirname "$archive")" && test "$(shasum -a 256 "$name")" = "$(cat checksums.txt)")
tar -xzf "$archive" -C "$tmp"
bundle="$tmp/$(basename "$archive" .tar.gz)"
test -s "$bundle/LICENSE"
cd "$tmp"
unset BIFROST_ADAPTERS BIFROST_SHEN_JIT YGGDRASIL_HOST COMPOSE
echo '(define double X -> (+ X X))' >double.shen
"$bundle/yggdrasil" shake double.shen out --host builtin
test -s out/kernel.kl
grep -F 'defun double' out/double.kl
test -s "$bundle/tests/fib.shen"
"$bundle/yggdrasil" shake "$bundle/tests/fib.shen" fib --host builtin
test -s fib/kernel.kl
grep -F 'defun fib' fib/fib.kl
test ! -e "$bundle/tests/fib.kl"
printf 'verified %s\n' "$archive"
