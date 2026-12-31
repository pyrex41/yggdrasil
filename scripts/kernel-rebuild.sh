#!/bin/sh
# Rebuild a pinned ShenOSKernel release from its Shen sources.
#
# This is deliberately separate from sync-kernel.sh. sync-kernel.sh installs
# the release's checked KLambda. This command verifies the same archive, can
# apply an explicitly supplied shen-compose layer to a scratch source tree,
# and invokes the upstream make.shen compiler with a selected stage-1 host.
# Nothing is written into this checkout unless --output points there.
set -eu
export LC_ALL=C

ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=
HOST=${SHEN_HOST:-}
COMPOSE=${SHEN_COMPOSE:-}
LAYER=
OUTPUT=
SOURCE_ARCHIVE=
SOURCE_ONLY=false

usage() {
  echo "usage: $0 [--version V] [--host SHEN-SCHEME] [--compose PATH --layer PATH] [--archive FILE] --output DIR [--source-only]" >&2
  exit 2
}
while [ "$#" -gt 0 ]; do
  case "$1" in
    --version) VERSION=$2; shift 2;;
    --host) HOST=$2; shift 2;;
    --compose) COMPOSE=$2; shift 2;;
    --layer) LAYER=$2; shift 2;;
    --archive) SOURCE_ARCHIVE=$2; shift 2;;
    --output) OUTPUT=$2; shift 2;;
    --source-only) SOURCE_ONLY=true; shift;;
    --help) usage;;
    *) usage;;
  esac
done
[ -n "$OUTPUT" ] || usage
[ "$SOURCE_ONLY" = true ] || [ -n "$HOST" ] || usage
command -v jq >/dev/null 2>&1 || { echo "kernel-rebuild: jq is required" >&2; exit 1; }
command -v tar >/dev/null 2>&1 || { echo "kernel-rebuild: tar is required" >&2; exit 1; }
if command -v sha256sum >/dev/null 2>&1; then
  HASH_CMD="sha256sum"
else
  HASH_CMD="shasum -a 256"
fi

[ -n "$VERSION" ] || VERSION=$(jq -er .default_kernel "$ROOT/versions.json")
PIN=$(jq -r --arg v "$VERSION" '.kernels[$v].sha256 // empty' "$ROOT/versions.json")
TAG=$(jq -r --arg v "$VERSION" '.kernels[$v].tag // empty' "$ROOT/versions.json")
[ -n "$PIN" ] && [ -n "$TAG" ] || { echo "kernel-rebuild: version $VERSION is not pinned" >&2; exit 1; }
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT INT TERM
ARCHIVE=$SOURCE_ARCHIVE
if [ -z "$ARCHIVE" ]; then
  ARCHIVE=$WORK/ShenOSKernel-$VERSION.tar.gz
  curl -fsSL --max-time 90 --retry 2 -o "$ARCHIVE" \
    "https://github.com/Shen-Language/shen-sources/releases/download/$TAG/ShenOSKernel-$VERSION.tar.gz"
fi
if command -v sha256sum >/dev/null 2>&1; then
  echo "$PIN  $ARCHIVE" | sha256sum -c -
else
  echo "$PIN  $ARCHIVE" | shasum -a 256 -c -
fi
tar -xzf "$ARCHIVE" -C "$WORK"
SRC=$WORK/ShenOSKernel-$VERSION

# Compose into a separate tree. A layer must name only source files and is
# intentionally optional so the upstream release remains the default oracle.
if [ -n "$LAYER" ]; then
  [ -n "$COMPOSE" ] || { echo "kernel-rebuild: --layer requires --compose" >&2; exit 1; }
  command -v "$COMPOSE" >/dev/null 2>&1 || [ -x "$COMPOSE" ] || { echo "kernel-rebuild: composer not executable" >&2; exit 1; }
  COMPOSED=$WORK/composed
  mkdir -p "$COMPOSED"
  cp -R "$SRC/." "$COMPOSED/"
  mkdir -p "$COMPOSED/sources"
  FILES="core declarations dict load macros prolog reader sequent sys t-star toplevel track types writer yacc"
  set --
  for f in $FILES; do set -- "$@" --file "$f.shen"; done
  "$COMPOSE" --source "$SRC/sources" "$@" --layer "$LAYER" --output "$COMPOSED/sources"
  SRC=$COMPOSED
fi

mkdir -p "$OUTPUT"
[ -z "$(ls -A "$OUTPUT")" ] || { echo "output directory must be empty" >&2; exit 2; }
cp -R "$SRC/." "$OUTPUT/"
if [ "$SOURCE_ONLY" = false ]; then
  # Match the upstream Makefile's klambda-kernel target. Removing the archive's
  # prebuilt directory proves the following files came from make.shen.
  rm -rf "$OUTPUT/klambda"
  mkdir -p "$OUTPUT/klambda"
  (cd "$OUTPUT" && "$HOST" eval -l make.shen -e '(make)')
fi
(cd "$OUTPUT" && find sources -type f -name '*.shen' -print | sort | xargs $HASH_CMD > "$WORK/source-hashes")
SOURCE_HASH=$($HASH_CMD "$WORK/source-hashes" | awk '{print $1}')
printf '%s\n' "version=$VERSION" "tag=$TAG" "archive-sha256=$PIN" "source-sha256=$SOURCE_HASH" > "$OUTPUT/kernel-rebuild.receipt"
if [ "$SOURCE_ONLY" = true ]; then
  printf 'kernel-rebuild: source-only version=%s tag=%s archive-sha256=%s source-sha256=%s\n' "$VERSION" "$TAG" "$PIN" "$SOURCE_HASH"
  exit 0
fi
if [ "$SOURCE_ONLY" = false ]; then
  for f in toplevel core sys dict sequent yacc reader prolog track load writer macros declarations types t-star init; do
  [ -s "$OUTPUT/klambda/$f.kl" ] || { echo "kernel-rebuild: compiler did not emit klambda/$f.kl" >&2; exit 1; }
  done
fi
printf 'kernel-rebuild: version=%s tag=%s archive-sha256=%s\n' "$VERSION" "$TAG" "$PIN"
printf 'kernel-rebuild: output=%s\n' "$OUTPUT"
printf 'kernel-rebuild: compare generated klambda/*.kl with KLambda/%s/*.kl\n' "$VERSION"
