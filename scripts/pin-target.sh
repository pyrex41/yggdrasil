#!/bin/sh
# Records a target release in versions.json: the revision and its Nix hash.
# The row is left `declared`; only a run that checked it may call it verified.
#
#   scripts/pin-target.sh KERNEL TARGET REPO REV
set -eu
[ $# -eq 4 ] || { echo "usage: $0 KERNEL TARGET REPO REV" >&2; exit 2; }
ROOT=$(cd "$(dirname "$0")/.." && pwd)
hash=$(nix flake prefetch --json "github:pyrex41/$3/$4" |
    python3 -c 'import json, sys; print(json.load(sys.stdin)["hash"])')
python3 - "$ROOT/versions.json" "$1" "$2" "$4" "$hash" <<'PY'
import json, sys
path, kernel, target, rev, digest = sys.argv[1:]
table = json.load(open(path))
table["sets"][kernel]["targets"][target] = {"rev": rev, "hash": digest, "status": "declared"}
open(path, "w").write(json.dumps(table, indent=2) + "\n")
PY
