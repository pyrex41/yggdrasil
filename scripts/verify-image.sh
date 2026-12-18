#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sh scripts/build-image.sh "$work/ygg"
sh scripts/build-image.sh "$work/repeat"
cmp "$work/ygg" "$work/repeat"
sh scripts/build-image.sh --reference "$work/unshared"
shared=$(wc -c <"$work/ygg")
plain=$(wc -c <"$work/unshared")
echo "saved image bytes, shared $shared, unshared $plain"
test "$shared" -lt "$plain"
if [ "${VERIFY_POSIX:-0}" = 1 ]; then
  sh scripts/build-image.sh --posix "$work/first"
  sh scripts/build-image.sh --posix "$work/next"
  cmp "$work/first/ygg-image" "$work/next/ygg-image"
  sh scripts/build-image.sh --posix "$work/fault" --test-rollback
  mv "$work/first" "$work/relocated app"
fi
scripts/build-reference.sh "$work/reference"
go build -trimpath -o "$work/release" .
cp yggdrasil.shen tests/fib.shen tests/typed-ok.shen tests/typed-bad.shen "$work/"
cp tests/init-order-bad.shen tests/tla-election.shen "$work/"
mkdir "$work/lib"
cp tests/lib/tla.shen tests/lib/election.shen "$work/lib/"
cd "$work"
unset YGGDRASIL_KEEP_TMP
# Protect user-owned sibling files during successful and rejected exports.
printf '(defun fail () ignored)\n' >special.shen
printf 'keep this file\n' >sentinel
for file in special init-order-bad tla-election lib/tla lib/election; do
  cp sentinel "$file.kl"
done
for cli in ygg release; do
  for mode in full slice; do
    set --
    if [ "$mode" = full ]; then set -- --no-shake; fi
    out="$cli-$mode-memory"
    mkdir "$out"
    "./$cli" shake tla-election.shen "$out" --host builtin "$@"
    for f in tla election tla-election; do test -s "$out/$f.kl"; done
    for f in kernel.kl yggdrasil.manifest yggdrasil.manifest.txt; do
      cmp "ygg-$mode-memory/$f" "$out/$f"
    done
  done
  mkdir "$cli-special" "$cli-rejected"
  "./$cli" shake special.shen "$cli-special" --host builtin
  grep -Fx '(defun fail () shen.fail!)' "$cli-special/special.kl"
  if "./$cli" shake init-order-bad.shen "$cli-rejected" --host builtin >reject.log 2>&1; then exit 1; fi
  grep 'FAIL init-order' reject.log
  test ! -e "$cli-rejected/kernel.kl"
  for file in special init-order-bad tla-election lib/tla lib/election; do
    cmp sentinel "$file.kl"
  done
done
# Assert the reference used the original disk writer, even on a warm cache.
cp sentinel fib.kl
./release shake fib.shen external-memory --host "$YGGDRASIL_HOST"
cmp sentinel fib.kl
./reference shake fib.shen external-original --host "$YGGDRASIL_HOST"
grep 'defun fib' fib.kl
for f in kernel.kl yggdrasil.manifest yggdrasil.manifest.txt; do
  cmp "external-memory/$f" "external-original/$f"
done
mkdir existing
for file in kernel.kl fib.kl yggdrasil.manifest yggdrasil.manifest.txt; do
  cp sentinel "existing/$file"
done
for cli in ./release ./ygg; do
  if "$cli" shake fib.shen existing --host builtin --kernel 43.4 >wrong 2>&1; then exit 1; fi
  for f in existing/*; do cmp sentinel "$f"; done
done
./ygg kernels >catalog
./reference kernels >reference-catalog
test -s catalog
cmp catalog reference-catalog
# No kernel, caches, runtime, or application checkout in the image directory.
for mode in slice full prune reads; do
  set --
  case "$mode" in
    full) set -- --no-shake ;;
    prune) set -- --prune-init ;;
    reads) set -- --kernel 43.7 --port-reads '*stoutput*, native.global' --prune-init ;;
  esac
  mkdir "$mode"
  ./ygg shake fib.shen "$mode" "$@"
  mkdir "plain-$mode"
  ./unshared shake fib.shen "plain-$mode" "$@"
  ./reference shake fib.shen "ref-$mode" "$@" --host "$YGGDRASIL_HOST"
  for f in kernel.kl yggdrasil.manifest yggdrasil.manifest.txt; do
    test -s "$mode/$f"
    cmp "$mode/$f" "ref-$mode/$f"
    cmp "$mode/$f" "plain-$mode/$f"
  done
  for dir in "$mode" "ref-$mode" "plain-$mode"; do
    "$YGGDRASIL_HOST" eval -e "(map (fn eval-kl) (read-file \"$dir/fib.kl\"))" > "$dir.log"
    grep -Fx 'fib 20 = 6765' "$dir.log"
  done
  cmp "$mode.log" "ref-$mode.log"
  cmp "$mode.log" "plain-$mode.log"
done
# The bare and embedded launchers must agree on aliases and repeated flags.
for cli in ygg release; do
  mkdir "alias-$cli"
  "./$cli" shake fib.shen "alias-$cli" -host=builtin -kernel=43.7 \
      -no-shake=T --no-shake=0 -typecheck=FALSE
  for f in kernel.kl yggdrasil.manifest yggdrasil.manifest.txt; do
    cmp "alias-$cli/$f" "slice/$f"
  done
  if "./$cli" shake fib.shen "invalid-$cli" --no-shake=maybe >diagnostic 2>&1; then exit 1; fi
  grep -F 'invalid boolean value "maybe" for -no-shake: parse error' diagnostic
  test ! -e "invalid-$cli"
done
./ygg why fib.shen --trace + >why
./reference why fib.shen --trace + --host "$YGGDRASIL_HOST" >ref-why
grep -q '^trace +' why
cmp why ref-why
mkdir facts
./ygg facts fib.shen facts
./reference facts fib.shen ref-facts --host "$YGGDRASIL_HOST"
test -s facts/kernel.facts
diff -ru facts ref-facts
./ygg check typed-ok.shen >ok
grep 'yggdrasil-check: OK' ok
if ./ygg check typed-bad.shen >bad 2>&1; then exit 1; fi
grep 'yggdrasil-check: FAIL' bad
test ! -e callgraph-cache-43.7.shen
wc -c ygg
mkdir refused
if ./ygg shake fib.shen refused --kernel 43.4; then exit 1; fi
if ./ygg shake fib.shen refused --port-reads 'foo) (bad'; then exit 1; fi
test ! -e refused/kernel.kl
mkdir self
./ygg shake yggdrasil.shen self
./reference shake yggdrasil.shen ref-self --host "$YGGDRASIL_HOST"
test -s self/yggdrasil.kl
cmp self/kernel.kl ref-self/kernel.kl
cmp self/yggdrasil.manifest.txt ref-self/yggdrasil.manifest.txt

# Valid-looking stdout from a crashing host must never certify a shake.
cat >fake-host <<'HOST'
#!/bin/sh
echo 'yggdrasil-check: OK files=1 inferences=42 version=43.7'
exit 1
HOST
chmod +x fake-host
if ./reference shake typed-ok.shen crashed --host "$work/fake-host" --typecheck >crash.log 2>&1; then exit 1; fi
grep 'typecheck failed' crash.log
test ! -e crashed/kernel.kl

if [ "${VERIFY_POSIX:-0}" = 1 ]; then
  app="$work/relocated app/yggdrasil"
  # Mixed stdout and stderr, CRLF, long progress and an incomplete second record.
  cat >crlf-host <<'HOST'
#!/bin/sh
printf '%65536s\r\n' x
printf '\tyggdrasil-check: OK files=1 inferences=42 version=43.7 \r\n'
if [ "${EXTRA_RECORD:-}" = yes ]; then printf ' yggdrasil-check:\r\n' >&2; fi
HOST
  chmod +x crlf-host
  for cli in "$app" ./reference; do
    "$cli" check typed-ok.shen --host "$work/crlf-host" >checked.log
    if EXTRA_RECORD=yes "$cli" check typed-ok.shen --host "$work/crlf-host" >extra.log 2>&1; then exit 1; fi
    grep -q 'typecheck failed' extra.log
  done
  "$app" shake typed-ok.shen 'nested/checked output' --kernel=43.7 --typecheck --host builtin
  YGGDRASIL_HOST=builtin "$app" shake typed-ok.shen nested/plain
  for f in kernel.kl typed-ok.kl; do
    test -s "nested/plain/$f"
    cmp "nested/plain/$f" "nested/checked output/$f"
  done
  manifest='nested/checked output/yggdrasil.manifest.txt'
  grep -Fx typechecked=true "$manifest"
  grep -Fx typecheck-host=builtin "$manifest"
  grep -Fx typecheck-kernel=43.7 "$manifest"
  grep -v '^typecheck' "$manifest" >stripped
  cmp stripped nested/plain/yggdrasil.manifest.txt
  mkdir 'quote " c#34;'
  cp fib.shen 'quote " c#34;/fib.shen'
  cp sentinel 'quote " c#34;/fib.kl'
  "$app" shake 'quote " c#34;/fib.shen' nested/external --host "$YGGDRASIL_HOST"
  cmp sentinel 'quote " c#34;/fib.kl'
  for f in kernel.kl yggdrasil.manifest yggdrasil.manifest.txt; do
    cmp "nested/external/$f" "slice/$f"
  done
  ln -s "$YGGDRASIL_HOST" 'jit with spaces'
  for cli in ./release "$app"; do
    "$cli" why fib.shen --trace + --host "./jit with spaces" >spaced-why
    grep -q '^trace +' spaced-why
    YGGDRASIL_HOST="$work/jit with spaces" "$cli" shake fib.shen nested/spaced
    cmp slice/kernel.kl nested/spaced/kernel.kl
  done
  cat >host-prefix <<'HOST'
#!/bin/sh
set -eu
test "$1" = 'fixed,argument'
shift
exec "$@"
HOST
  chmod +x host-prefix
  prefix=$(printf '%s\tfixed,argument  %s' "$work/host-prefix" "$YGGDRASIL_HOST")
  YGGDRASIL_HOST="$prefix" "$app" shake fib.shen nested/prefix
  YGGDRASIL_HOST=./fake-host "$app" shake fib.shen nested/forced --host builtin
  cmp nested/forced/kernel.kl slice/kernel.kl
  if YGGDRASIL_HOST=./fake-host "$app" shake fib.shen nested/fromenv >fromenv 2>&1; then exit 1; fi
  grep 'external host failed' fromenv
  cmp nested/prefix/kernel.kl slice/kernel.kl
  "$app" shake fib.shen nested/positional --eval-style=positional --host "$YGGDRASIL_HOST script"
  cmp nested/positional/kernel.kl slice/kernel.kl
  cmp nested/positional/yggdrasil.manifest slice/yggdrasil.manifest
  test ! -e nested/positional/driver.shen
  if "$app" shake fib.shen nested/badstyle --eval-style invalid >badstyle 2>&1; then exit 1; fi
  grep 'unsupported eval style' badstyle
  "$app" shake --typecheck typed-ok.shen nested/external-checked --host="$YGGDRASIL_HOST"
  grep -Fx "typecheck-host=$YGGDRASIL_HOST" nested/external-checked/yggdrasil.manifest.txt
  cmp nested/external-checked/kernel.kl nested/plain/kernel.kl
  if "$app" shake typed-ok.shen nested/crashed --typecheck --host "$work/fake-host" >failed 2>&1; then exit 1; fi
  grep 'typecheck failed' failed
  test ! -e nested/crashed
  if "$app" shake fib.shen nested/empty --host /usr/bin/true >empty 2>&1; then exit 1; fi
  grep 'missing or empty artifact' empty
  "$app" facts fib.shen nested/facts >fact-report
  grep -F "dir=$PWD/nested/facts kernel=" fact-report
  diff -ru nested/facts ref-facts
  "$app" facts fib.shen nested/local-facts --host builtin >local-report
  grep -F "dir=$PWD/nested/local-facts kernel=" local-report
  diff -ru nested/local-facts ref-facts
  # A successful child that wrote nothing must not inherit old evidence.
  export EXISTING="$PWD/nested/external"
  cp -R nested/external before-rejection
  cp -R nested/external interrupted
  for f in kernel.kl fib.kl yggdrasil.manifest; do cp sentinel "interrupted/$f"; done
  echo prior=yes >>interrupted/yggdrasil.manifest.txt
  cp -R interrupted original
  if ./fault/yggdrasil shake fib.shen interrupted --host builtin >interrupt.log 2>&1; then exit 1; fi
  grep 'injected failure after first replacement' interrupt.log
  diff -ru original interrupted
  cp -R nested/external invalid-old
  echo user=fib.kl >>invalid-old/yggdrasil.manifest.txt
  cp -R invalid-old original-invalid
  cat >tamper <<'HOST'
#!/bin/sh
set -eu
for dir in "$EXISTING"/.ygg-export-*; do
  for f in kernel.kl fib.kl yggdrasil.manifest yggdrasil.manifest.txt; do
    cp "$EXISTING/$f" "$dir/"
  done
  case "$CHANGE" in
    duplicate) echo user=fib.kl >>"$dir/yggdrasil.manifest.txt" ;;
    ambiguous) echo kernel-version=43.4 >>"$dir/yggdrasil.manifest.txt" ;;
    empty-user) echo user= >>"$dir/yggdrasil.manifest.txt" ;;
    empty-version) echo kernel-version= >>"$dir/yggdrasil.manifest.txt" ;;
    spelling) mv "$dir/fib.kl" "$dir/tmp"; mv "$dir/tmp" "$dir/FIB.kl" ;;
    extra) touch "$dir/extra.kl" ;;
  esac
done
HOST
  chmod +x tamper
  for cli in "$app" ./release; do
    if "$cli" shake typed-ok.shen invalid-old --host builtin >old.log 2>&1; then exit 1; fi
    grep 'invalid previous export inventory' old.log
    diff -ru original-invalid invalid-old
    for CHANGE in duplicate ambiguous extra empty-user empty-version spelling; do
      if CHANGE=$CHANGE "$cli" shake fib.shen nested/external --host "$work/tamper" >tampered 2>&1; then exit 1; fi
      diff -ru nested/external before-rejection
    done
    mkdir -p conflict/yggdrasil.manifest.txt
    cp sentinel conflict/fib.kl
    if "$cli" shake fib.shen conflict --host builtin >conflicted 2>&1; then exit 1; fi
    cmp sentinel conflict/fib.kl
    test ! -e conflict/kernel.kl
    if "$cli" shake typed-ok.shen nested/external --host builtin >previous 2>&1; then exit 1; fi
    grep 'previous export' previous
    diff -ru nested/external before-rejection
  done
  cat >partial <<'HOST'
#!/bin/sh
set -eu
# Replay the old declarations while omitting their user program.
for f in kernel.kl yggdrasil.manifest yggdrasil.manifest.txt; do
  cp "$EXISTING/$f" "$EXISTING"/.ygg-export-*/
done
HOST
  chmod +x partial
  for cli in "$app" ./reference; do
    if "$cli" shake fib.shen nested/external --host "$work/partial" >partial.log 2>&1; then exit 1; fi
    grep 'user artifact' partial.log
    if "$cli" shake fib.shen nested/external --host /usr/bin/true >stale 2>&1; then exit 1; fi
    cmp nested/external/kernel.kl slice/kernel.kl
    if "$cli" facts fib.shen nested/facts --host /usr/bin/true >stale 2>&1; then exit 1; fi
    diff -ru nested/facts ref-facts
    "$cli" shake fib.shen nested/external --host "$YGGDRASIL_HOST"
    cmp nested/external/kernel.kl slice/kernel.kl
    test -z "$(find nested -name '.ygg-export-*' -print)"
  done
  "$app" why fib.shen --host=builtin --trace=+ >posix-why
  cmp posix-why ref-why
  "$app" shake fib.shen nested/reads --port-reads='*stoutput*, native.global' --prune-init
  cmp reads/kernel.kl nested/reads/kernel.kl
  cat >duplicate.shen <<'SHEN'
(pr "  yggdrasil-check: OK files=1 inferences=42 version=43.7c#10;" (stoutput))
SHEN
  for bad in typed-bad duplicate; do
    if YGGDRASIL_HOST=builtin "$app" shake --typecheck "$bad.shen" "nested/$bad" >"$bad.log" 2>&1; then exit 1; fi
    grep 'typecheck failed' "$bad.log"
    test ! -e "nested/$bad"
  done
  grep 'name=bad' typed-bad.log
  test "$(grep -c 'yggdrasil-check: OK' duplicate.log)" = 2
fi
