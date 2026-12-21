#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/build/web"
cp -r ai scripts vehicles systems data project.godot export_presets.cfg scenes "$stage/"
# The editor addon installs the desktop asset. Web mounts the original GLB separately.
sed -i '/^enabled=.*spa_asset/d' "$stage/project.godot"
godot --headless --path "$stage" --export-release Web "$stage/build/web/index.html"
python3 tools/package_web.py "$stage/build/web"
mkdir -p "$stage/build/web/spa" build
cp assets/tracks/spa_parts/{manifest.json,part-*.bin} "$stage/build/web/spa/"
python3 - "$stage/build/web/spa" <<'PY'
import json, sys, hashlib, pathlib
root = pathlib.Path(sys.argv[1])
manifest = json.loads((root/'manifest.json').read_text())
digest = hashlib.sha256()
for part in manifest['parts']:
    data = (root/part['file']).read_bytes()
    if hashlib.sha256(data).hexdigest()!=part['sha256']:
        raise SystemExit('Incorrect part '+part['file'])
    digest.update(data)
if digest.hexdigest()!='e34248638810b3bd64b794075384e3e07a6d92969f71430524472dd63cd5c0b1':
    raise SystemExit('Wrong Spa GLB')
PY
mkdir -p build/web
cp -r "$stage/build/web/." build/web/
