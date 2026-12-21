#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
run() {
  echo "==> $*"
  timeout 120 "$@" >"$log" 2>&1 || { cat "$log"; return 1; }
  cat "$log"
  if grep -Eq 'SCRIPT ERROR|(^|[[:space:]])ERROR:' "$log"; then return 1; fi
}
if [[ -f assets/tracks/spa_parts/manifest.json ]]; then
  python3 tools/install_spa_asset.py
fi
run "$GODOT" --headless --editor --import --quit
for script in tests/*_test.gd; do run "$GODOT" --headless --path . --script "$script"; done
run "$GODOT" --headless --path . --fixed-fps 60 --quit-after 360
python3 tests/validate_sqlite.py
python3 tests/test_import_race_records.py
