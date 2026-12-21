# Spa-Francorchamps 2022 (user-provided model)

Place the original `circuit_de_spa-francorchamps_2022_layout.glb` here as `spa_2022.glb` and reopen Godot to import it. The model is 161,370,096 bytes; SHA-256:
`e34248638810b3bd64b794075384e3e07a6d92969f71430524472dd63cd5c0b1`.

The project defaults to Spa when the model is imported. Before that it retains the three fictional test tracks, and does not expose Spa in the track selector. No cloud download/billing is needed. The model exceeds the regular GitHub per-file size limit; do not commit its generated textures or the Godot import cache. Use an owner-approved asset distribution approach after verifying any free storage limits.

## Attribution
Circuit de Spa-Francorchamps 2022 layout by **Dave Love SketchFab** ([creator](https://sketchfab.com/Tyler_Dave)), [original model](https://sketchfab.com/3d-models/circuit-de-spa-francorchamps-2022-layout-ac681fbf548144498c130c3aa0adeb54), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), as declared in the supplied GLB metadata. The source GLB has not been modified. Route samples and gameplay integration are derived adaptations.

## Current integration limitations
The 7,013.44 m gameplay line is estimated from the model's edge markings, including a bridged marking gap. Start/finish, sectors and pit offsets are provisional, not official timing or pit geometry. Ground height is derived from the centerline rather than triangle collision; walls and off-track terrain are not physically modeled. Mobile mesh/texture performance, Android export and an entire player-driven lap have not been verified. Do not represent this as a production-ready circuit.

The route can be regenerated locally with NumPy and SciPy: `python tools/generate_spa_route.py assets/tracks/spa_2022.glb data/circuits/spa_route.json`. It is calibrated only for the supplied file hash.
