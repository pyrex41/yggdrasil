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
if [ -n "${SHEN_JIT_SOURCE:-}" ]; then
  nm "$bundle/yggdrasil-single" >"$tmp/symbols"
  for adapter in fs process; do
    grep -Eq " [Tt] _?shen_${adapter}_abi$" "$tmp/symbols"
  done
fi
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
# Move only the new executable. Neither PATH nor sibling files should
# be necessary for the built-in commands. Test from a separate caller.
mkdir "one file" "caller café" "private space"
mv "$bundle/yggdrasil-single" "one file/renamed"
export TMPDIR="$tmp/private space"
(
  cd "caller café"
  exe="$tmp/one file/renamed"
  mkdir lib
  printf invalid >lib/shen-fs.so
  printf invalid >lib/shen-process.so
  cp ../double.shen .
  PWD="$tmp" PATH="" "$exe" shake double.shen out --host builtin
  diff -ru ../out out
  echo '(define twice {number --> number} X -> (+ X X))' >"typed file.shen"
  PATH="" "$exe" shake "typed file.shen" "checked out" --typecheck --host builtin
  test -s "checked out/typed file.kl"
  rc=0
  PATH="" "$exe" shake double.shen failed --typecheck --host builtin >log 2>&1 || rc=$?
  test "$rc" = 1
  grep 'no type signature' log
  test ! -e failed
)
test -z "$(ls -A "$TMPDIR")"
printf 'verified %s\n' "$archive"
