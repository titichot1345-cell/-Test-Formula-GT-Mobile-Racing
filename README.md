# Formula GT Mobile Racing (Godot 4)

An original open-wheel mobile racing prototype with three original closed test-track layouts. The code uses gameplay estimates, not official F1/Pirelli engineering data or measured telemetry.

## Current playable systems

- Five-lap race with three AI opponents, one-lap qualifying with grid order from simulated times, three-second starting light countdown, fixed-step 240 Hz simulation clock, standings, finish order, estimated running gaps and measured finish-time gaps, and restart.
- Live sprung 6-DoF player driving model with four independent compliant contact patches, combined tyre forces and aerodynamic forces, adjustable steering assist, traction-control approximation, automatic/manual gears, DRS drag reduction, ERS energy and pit limiter.
- AI has different paces, smooth traffic-aware lane changes, following-speed control, tyre-saving heuristics and weather/wear-based pit stops. Player/AI capsule-style impulse contact applies separation, angular response, speed loss and tyre damage. AI remains kinematic.
- Seven data-driven compounds and four wheel states: surface/core temperature, pressure, age, wear, grip and degradation. Shared weather/water model, 23 circuit stress profiles and a tyre strategy recommendation.
- A separate visible outer pit lane has entry/exit ramps, marked service bay, automatic speed limiting and stationary tyre service. AI follows the same lane; tyre replacement occurs after service completes.
- Lap timing checks forward progression and track limits; an invalid lap does not count. Race-control displays warnings and flags, vehicle recovery with lap invalidation and prototype 5-second penalties for every three track-limit warnings, and a timed virtual safety car following severe contact. Finish classification includes time penalties.
- Dashboard: standings, live pedals/DRS/ERS, sectors, tyre loads, slip-based thermal wear, estimated engine/brake temperatures, completed-lap delta, position-matched live reference-lap delta (101 samples), session sector bests including AI, and pit strategy.
- Five control modes: virtual wheel, buttons, accelerometer, gyroscope and gamepad. Local layout/settings persistence, analogue pedal values, optional haptics, focus-loss input clearing.
- Track curb instances are batched using MultiMesh, rain particles and wet-road tint respond to weather, and HUD refreshes at about 10 Hz.

## Running and testing locally (free)

Use Godot 4 and Python 3. No paid services or cloud CI are needed.

```sh
bash tests/run_local_checks.sh
```

This imports the project, runs all Godot smoke/regression scripts, checks a 360-frame fixed-60-FPS headless launch, and independently builds and validates both SQLite schema variants. The wrapper checks log errors as well as exit status because a GDScript assertion can be printed even when the process exits with code zero.

Keyboard: W/up for throttle, S/down for brake, A/left and D/right for steering. Mobile controls are on screen. Use LIVE to inspect telemetry, TRACK to switch original layouts, QUALIFY to run a one-lap timed session and RACE to use its grid, RECOVER to reset a stopped/overturned car with a penalty, and RESTART to reload.

## Known limitations / next development

- The 240 Hz clock drives the live sprung 6-DoF vehicle. This compliant-contact model now integrates four player wheel angular speeds and reaction torques. Separate unsprung wheel masses, real suspension geometry, differential and measured engine/aero/tyre maps remain future work. Brake/engine temperatures are estimated, not measured.
- AI lane changes and pit path are kinematic; contact against AI uses an impulse on the player plus an AI speed loss rather than a reciprocal two-rigid-body solver. Advanced overtaking, fully reciprocal rigid-body physics, formal multi-stage qualifying and complete racing regulations remain unimplemented. The one-lap qualifying mode times simulated solo AI runs and the player, then sorts the next race grid.
- TRACK changes between GT OVAL, GT DOUBLE BEND and GT TECHNICAL (original geometry); TYRE PROFILE changes stress/weather profiles, not real venue geometry. Rain particles and surface tint are stylized.
- Position-matched reference trace uses angular progress on the selected closed track; session sector bests include simulated AI. Running gaps/intervals are estimates; classified finish gaps are measured by the simulation clock. DRS/ERS are gameplay approximations, not FIA-compliant zone/energy rules.
- Android arm64 debug export preset added with a provisional package ID org.formulagt.mobile and VIBRATE permission. Android SDK, export templates, signing and actual device controls, orientation, controller calibration, frame rate, safe areas and haptics still require validation. No APK release or Android test is claimed.
- The F1 database schema is independently validated locally. An offline normalized race-bundle importer records SHA-256 provenance and rejects conflicts; actual 2023 records still need retrieval and independent verification. Never treat simulated fixtures as historical data. See docs/OFFLINE_RACE_DATA_IMPORT.md.
- Existing SQLite CI workflow's modular glob includes the master schema; the local Python validator explicitly excludes it. CI workflow changes or runs are deferred pending quota verification.

See QA_LOG.md for dated test results and TOOLING_POLICY.md for mandatory free-only constraints.

### Spa-Francorchamps 2022
The original user-supplied model is bundled in 27 verified binary parts and reconstructed on first Godot editor open (or via `python3 tools/install_spa_asset.py`). See [asset setup, attribution and validation limits](assets/tracks/README.md). When the reconstructed GLB is imported, Spa is the default layout; the original test layouts remain available. The road-marking-derived route supports elevation, AI/grid placement and normalized lap progress, with provisional pit mapping.

### Vehicle engineering
See [fleet inventory, simulation assumptions and validation backlog](docs/FLEET_AUDIT.md). The four Godot entries use original procedural models. Only the player uses sprung dynamics. Player wheels display integrated angles. AI wheels estimate rolling distance. See [wheel assumptions](docs/WHEEL_REACTION.md). The separate web garage is unchanged.

### Full Spa Web release

Run `bash tools/build_web.sh` with Godot 4.8 stable and the matching single-thread
Web templates, then `node tests/web_package_test.mjs` with Node 24. Publish
the contents of build/web/ under the godot/ subdirectory of the existing Pages site.
Keep the root web game separate. Serve over HTTPS with WebGL 2, WebAssembly,
DecompressionStream and Web Crypto. Landscape is recommended.

This build uses all 161,370,096 bytes of the supplied GLB. The shell downloads 27
parts with three workers, verifies the assembled SHA-256 and preloads the original
file into the Godot virtual filesystem. SpaGLB imports the scene with GLTFDocument.
Web uses the same derived centerline, elevation, tyre physics and grid as desktop.
The camera has a minimum target height relative to the sampled terrain.
There is no substitute road mesh. The estimated pit route, bridged marking gap,
centerline ground approximation and missing wall physics still apply.
See [asset provenance](assets/tracks/README.md) and the web credits page.

Expect roughly 171 MB for a cold load plus substantial RAM and GPU memory.
Full scene parsing is synchronous, including on session reload. Devices with limited
memory may close the tab. Android hardware performance has not been validated.
