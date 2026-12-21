#!/usr/bin/env python3
"""Offline, dependency-free reconstruction of the exact tracked Spa GLB."""
import hashlib
import json
import os
from pathlib import Path
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PARTS = ROOT / 'assets' / 'tracks' / 'spa_parts'
OUTPUT = PARTS.parent / 'spa_2022.glb'
EXPECTED_SIZE = 161370096
EXPECTED_SHA256 = 'e34248638810b3bd64b794075384e3e07a6d92969f71430524472dd63cd5c0b1'

def digest(path: Path):
    with path.open('rb') as stream:
        sha = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            sha.update(block)
        return sha.hexdigest()

def install():
    if OUTPUT.exists():
        if OUTPUT.stat().st_size == EXPECTED_SIZE and digest(OUTPUT) == EXPECTED_SHA256:
            print('Spa asset already installed and verified.')
            return
        raise SystemExit(f'Refusing to overwrite unexpected existing file: {OUTPUT}')
    manifest = json.loads((PARTS / 'manifest.json').read_text())
    if manifest['size'] != EXPECTED_SIZE or manifest['sha256'] != EXPECTED_SHA256:
        raise ValueError('Unexpected asset manifest')
    tmp = None
    try:
        with tempfile.NamedTemporaryFile(dir=OUTPUT.parent, prefix='.spa-', suffix='.tmp', delete=False) as stream:
            tmp = Path(stream.name)
            for index, part in enumerate(manifest['parts']):
                name = f'part-{index:03}.bin'
                if part['file'] != name:
                    raise ValueError('Unexpected part name')
                data = (PARTS / name).read_bytes()
                if len(data) != part['size'] or hashlib.sha256(data).hexdigest() != part['sha256']:
                    raise ValueError(f'Invalid asset part: {name}')
                stream.write(data)
        if tmp.stat().st_size != EXPECTED_SIZE or digest(tmp) != EXPECTED_SHA256:
            raise ValueError('Reassembled GLB does not match original hash')
        # Exclusive hard link avoids overwriting a concurrently installed file.
        try:
            os.link(tmp, OUTPUT)
        except OSError:
            if OUTPUT.exists():
                raise
            # Some mobile filesystems do not support hard links.
            tmp.rename(OUTPUT)
        print(f'Installed and verified {OUTPUT} ({EXPECTED_SIZE} bytes).')
    finally:
        if tmp is not None:
            tmp.unlink(missing_ok=True)

if __name__ == '__main__':
    install()
