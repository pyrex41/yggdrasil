#!/bin/sh
# Build from the verified upstream release, leaving the input archive intact.
set -eu
here=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
archive=${1:?path to shen-jit-0.16.tar.gz}
out=${2:?new build directory}
expected=$(awk -F '"' '$1 == "jit_source_sha256 = " {print $2}' "$here/../../compose/tool.lock")
test -n "$expected"
test "$(shasum -a 256 <"$archive" | awk '{print $1}')" = "$expected" || {
  echo 'unexpected Shen/JIT source archive' >&2; exit 1;
}
mkdir "$out"
tar -xzf "$archive" --strip-components=1 -C "$out"
cd "$out"
case $(uname -s) in
  Darwin) export_flag=-Wl,-export_dynamic,-S ;;
  Linux) export_flag=-Wl,--export-dynamic,-S ;;
  *) exit 2 ;;
esac
# Both adapters export the same version constant from include/shen.h.
# Give the process copy a private name so FFI lookup sees a single version.
cc -std=c11 -O2 -Iinclude -Dshen_api_version=shen_process_api_version \
  -c lib/process.c -o process-adapter.o
CFLAGS="-std=c11 -O2 -falign-functions=32" make -j2 build/shen-jit.img \
  LDLIBS="-Iinclude lib/fs.c process-adapter.o -lm -ldl -lpthread $export_flag"
strip -x build/runtime -o runtime-stripped
cat runtime-stripped build/shen-jit.img >shen-jit
chmod +x shen-jit
# Load the adapter selection in the same source unit as its declaration.
# Adding an extra module would shift the compiler's fresh variable names.
for mod in fs process/process; do
  cat "$here/${mod##*/}.shen" "lib/$mod.shen" >input.shen
  mv input.shen "lib/$mod.shen"
done
./shen-jit --version
