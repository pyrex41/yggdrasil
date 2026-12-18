#!/bin/sh
# Generate just the extra forms. Keep the original shaker untouched.
set -eu
cd "$(dirname "$0")/.."
tool=${COMPOSE:-shen-compose}
if [ "$("$tool" --version)" != "shen-compose 0.4.0" ]; then
  echo "Expected shen-compose 0.4.0" >&2
  exit 1
fi
mkdir -p compose/generated
exec "$tool" --config compose.shen --only-changed "$@"
