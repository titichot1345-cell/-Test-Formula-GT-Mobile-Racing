# Spa-Francorchamps 2022 (user-provided model)

The exact original GLB is committed as 27 binary parts of at most 6,000,000 bytes under `spa_parts/`. The manifest records the byte size and SHA-256 of each part. No Git LFS, paid storage, GitHub Actions, or external asset download is required.

- **Godot editor (including Android):** open the project; the enabled Spa Asset Installer editor plugin reconstructs and verifies `spa_2022.glb` automatically before requesting an asset rescan. Wait for import to finish. A headless first launch with `--import --quit` may exit after reconstruction but before the rescan; run it again or use the CLI below first.
- **Command line / CI:** run `python3 tools/install_spa_asset.py`, then `godot --headless --editor --import --quit`. The installer requires no third-party modules.
- **Manual option:** copy the supplied original file as `assets/tracks/spa_2022.glb`.

Original: 161,370,096 bytes, SHA-256 `e34248638810b3bd64b794075384e3e07a6d92969f71430524472dd63cd5c0b1`. Both installers verify the complete hash before publishing the assembled file, reject a conflicting existing GLB, and delete temporary output on failure. The project defaults to Spa after import; the three fictional test tracks remain available. Generated GLB, extracted textures and Godot cache are not committed. The parts and editor addon are excluded from Android exports so they do not duplicate the imported asset.

## Attribution
Circuit de Spa-Francorchamps 2022 layout by **Dave Love SketchFab** ([creator](https://sketchfab.com/Tyler_Dave)), [original model](https://sketchfab.com/3d-models/circuit-de-spa-francorchamps-2022-layout-ac681fbf548144498c130c3aa0adeb54), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), as declared in the supplied GLB metadata. The source GLB has not been modified. Route samples and gameplay integration are derived adaptations.

## Current integration limitations
The 7,013.44 m gameplay line is estimated from the model's edge markings, including a bridged marking gap. Start/finish, sectors and pit offsets are provisional, not official timing or pit geometry. Ground height is derived from the centerline rather than triangle collision; walls and off-track terrain are not physically modeled. Mobile mesh/texture performance, Android export and an entire player-driven lap have not been verified. Do not represent this as a production-ready circuit.

The route can be regenerated locally with NumPy and SciPy: `python tools/generate_spa_route.py assets/tracks/spa_2022.glb data/circuits/spa_route.json`. It is calibrated only for the supplied file hash.
