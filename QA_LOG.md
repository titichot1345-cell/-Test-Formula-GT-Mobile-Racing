# Formula GT Mobile Racing — QA and Tool Usage Log

Updated: 2026-12-11

## Current verified environment
- GitHub repository: titichot1345-cell/-Test-Formula-GT-Mobile-Racing
- Default branch: main; repository is private.
- Deepnote project: Formula GT — F1 Historical Data
- Deepnote project has one notebook and no attached integrations.
- Deepnote machine: CPU Basic, 2 vCPU / 5 GiB RAM; currently running.
- Deepnote machine availability check: Basic is available. CPU Plus, CPU Performance, CPU High memory, GPU T4 and GPU L4 are unavailable; Deepnote reports that free monthly machine quota may be exhausted or paid machines are unavailable.
- No new machine was started and no billing setting was changed.
- Existing Deepnote exports include a Bahrain 2023 SQLite database, audit CSV/JSON and a Godot import ZIP.
- The historical-data notebook is not scheduled. Its latest recorded run is 2026-12-11 15:45:49 UTC.
- No external data integrations are attached to the Deepnote project.

## Game repository inspection
- README documents tyre simulation, telemetry/LIVE dashboard and an initial RaceManager/AI integration.
- Smoke-test scripts exist:
  - godot --headless --path . --script res://tests/tyre_system_smoke_test.gd
  - godot --headless --path . --script res://tests/race_manager_smoke_test.gd
- The README explicitly says the race-manager smoke test has not been run in its environment.
- The README contains an inconsistency: one section says opponent-car simulation is absent, while a later section describes three spawned AI cars. Reconcile this with the actual scenes/scripts and an in-engine test before treating AI racing as complete.
- Godot runtime and physical Android validation are not confirmed by this inspection.
- No GitHub Actions workflow was added or run; CI minutes/remaining quota were not verified.

## Test status
| Check | Status | Notes |
|---|---|---|
| GitHub repository access | PASS | Repository metadata and README retrieved |
| Deepnote project inventory | PASS | Project, notebook, files and integrations inspected |
| Free machine availability | PARTIAL | Basic available; larger machines unavailable |
| Tyre smoke test | NOT RUN | Godot runtime not invoked |
| RaceManager smoke test | NOT RUN | Godot runtime not invoked |
| Android device test | NOT RUN | No device-side execution evidence |
| CI workflow | NOT CONFIGURED | Avoided pending quota verification |

## Known issues / next verification
1. Reconcile the README's conflicting statements about AI opponents.
2. Run both Godot smoke tests in Godot 4 and record the exact engine version and output.
3. Inspect the previously reported Variant type-inference warning at the speed_factor calculation; confirm whether it still exists before editing.
4. Validate the SQLite schema, row counts, foreign keys and audit status before expanding beyond Bahrain 2023.
5. Verify Android touch controls, orientation, performance and GLB asset import on the actual target device.

## Change log
- 2026-12-11: Added this free-only tooling policy and initial QA inventory.
- 2026-12-11: No paid services, subscriptions, credits, cloud machine changes or CI runs were initiated.


## Touch Control implementation (2026-12-12)
- Added `systems/input/touch_control.gd` with independent touch-index tracking for concurrent steering/pedal inputs, three steering modes, adjustable assist, editable saved layout, DRS/ERS/pit-limiter toggles and gear controls.
- Connected touch values to the existing custom player movement model in `scripts/main.gd`.
- Added `tests/touch_control_smoke_test.gd` and `docs/TOUCH_CONTROL.md`.
- DRS/ERS are prototype gameplay approximations; no FIA DRS zone logic or ERS energy-harvesting model is claimed.
- Static source review completed; Godot is not installed in this execution environment, so the smoke test and Android device test were NOT RUN.
- No paid tools, cloud machines, paid APIs or CI workflows were used.


## Monoposto-inspired control expansion (2026-12-12)
- Added five input modes: on-screen wheel, buttons, accelerometer tilt, gyroscope steering and controller.
- Added Driving Controls panel for steer sensitivity, accelerator/brake pressure, steering helper, anti-spin and pedal slide sensitivity.
- Touch and controller analog pedal values now feed both the engine/brake force calculation and tyre model.
- Anti-spin reduces engine force under combined steering and throttle; this is a simplified game traction-control approximation, not a measured tyre-slip model.
- Added controller stick/triggers and shoulder-button shifting.
- Enabled Android accelerometer and gyroscope project settings.
- Optional haptic track-limit warning was added; check Android export VIBRATE permission.
- Smoke test expanded for new modes and settings.
- No Monoposto source code, assets or exact screen design copied.
- Godot runtime and actual Android/gyro/gamepad tests remain NOT RUN.


## Touch-control recovery and final source review (2026-12-12)
- Replaced the incomplete TouchControl script with a complete, self-contained implementation after static inspection identified a truncated file.
- Confirmed the control script now contains the input, multi-touch, layout save/load, settings save/load, state publication and drawing functions.
- Confirmed the game script consumes analog throttle/brake values in both engine/brake force and tyre simulation, and receives steering, assist, sensitivity, anti-spin, DRS/ERS and pit-limiter state.
- Confirmed the project enables accelerometer and gyroscope settings; controller support reads the left stick and analog triggers and uses shoulder buttons for gear changes.
- Updated the smoke test to cover all five input modes, pedal pressure normalization, two-touch pedal input, simultaneous left/right cancelation, steering, settings and layout persistence logic.
- Static repository checks completed. Godot parser/runtime, the smoke test, actual Android sensors, controller hardware, haptics and performance remain NOT RUN in this environment.
- Android export must be checked for VIBRATE permission before haptic feedback can be relied on. Sensor axes and controller mappings need device calibration.
- All work used the existing free GitHub repository tools; no paid tools, cloud machines, paid APIs, or CI workflows used.

## PR #15 gameplay integration and local validation (2026-12-21)
- Baseline: branch fix/physics-and-gameplay-stability, commit 4defd92bb6c4ae03934579df17356746d843feb3. The original project.godot failed to parse a three-component Color constructor; timing and gear ratio type inference also failed.
- Corrected Godot project settings, explicit script types, camera initialization, fixed-clock integration, valid forward laps/track-limit invalidation, pit countdown, AI lanes and strategy, approximate contact, input focus/settings/overlay behavior, actual live dashboard values, finish-state flags, curb instancing and HUD refresh.
- Added tests/gameplay_regression_test.gd, tests/run_local_checks.sh, tests/validate_sqlite.py. Test runner checks errors even if Godot returns exit code zero.
- Local runtime: Godot 4.8.stable.official.6b1d9928d, standard single-precision Vector3. Gravity smoke test originally failed a 1e-5 tolerance; measured -9.81001281738281 m/s after 240 steps, so the tolerance is now 1e-4 m/s (no integration result was altered).
- Results: all five Godot scripts (gameplay regression, physics kernel, race manager, touch control, tyre system) completed with exit code 0 and no SCRIPT ERROR; a 120-frame headless game launch completed with exit code 0. Commands: godot --headless --path . --script tests/<name>.gd, godot --headless --path . --quit-after 120.
- Python local SQLite validation independently applies modules 01–16 (not 00), compares schema definitions, exercises query/provenance/index assertions, foreign keys and integrity checks, and rejects three invalid FK fixtures. Command: python3 tests/validate_sqlite.py — PASS.
- No paid API, paid tool, CI activation or Android export invoked. The existing SQLite workflow was not modified: it can include the master schema in its modular build and needs a separate quota-safe correction.
- Android hardware, full-length manual races, rendering performance, physical pit lane, full 6-DoF live integration, full collision simulation and real F1 data ingestion are not validated or complete. PR remains draft for review; do not merge automatically.

## Follow-up: reference timing, traffic and race starts (2026-12-21)
- Owner explicitly changed the merge policy to merge verified changes into main automatically. PR #15 was merged, merge commit 4fc383334493db5156b6c704b13c1d9e371bbca4.
- Added interpolated timing splits, a 101-point valid-best-lap reference trace and live position delta; invalid laps cannot update sector personal bests. Lap-boundary residual time carries into the next lap.
- Added traffic-aware AI following and bounded lateral lane changes with adjacent-lane clearance checks; wet tyre decisions use hysteresis including drying conditions.
- Added a three-second start countdown that does not advance recorded race time, and measured gaps between finished drivers. Existing planar vehicle remains the active driving model.
- Test environment: Godot 4.8 stable, Python SQLite 3.55.0. New timing_trace_regression_test.gd and ai_traffic_regression_test.gd cover delta, invalid sectors and traffic avoidance. Full suite results recorded below.
- Final validation: all seven Godot scripts returned exit 0 with no SCRIPT ERROR; headless main scene ran 360 frames at fixed 60 FPS with exit 0; independent SQLite schema, query, index, provenance and FK checks passed. Commands: godot --headless --path . --script tests/<name>.gd; godot --headless --path . --fixed-fps 60 --quit-after 360; python3 tests/validate_sqlite.py.
- No CI workflow activation, paid tool, Android export or device test. Full 6-DoF live physics and physical pit lane remain outstanding.

## Live 6-DoF, physical pit lane and race control (2026-12-21)
- Baseline: main fb592214975fadac9d6fab6279dd9cec887a1088, PR #16 merged.
- Integrated live sprung four-contact 6-DoF model, load/slip telemetry, estimated brake and engine thermal response, grip-limited combined tyre forces, aero and impulse contact against kinematic AI. Added physical outer pit lane, player/AI service and lane limiting, wet road tint and rain particles. Added timed VSC and classified track-limit time penalties.
- Godot 4.8.stable.official.6b1d9928d headless: all 10 smoke/regression scripts passed with exit 0 and no SCRIPT ERROR; 360-frame fixed-60-FPS main scene completed. The standalone physical vehicle drove a valid complete lap in 20.156 s using a diagnostic controller; AI entered the pit bay, serviced tyres, and exited. This is a synthetic test, not a real track lap or manual Android test.
- Commands: godot --headless --editor --import --quit; godot --headless --path . --script tests/<name>.gd; godot --headless --path . --fixed-fps 60 --quit-after 360.
- No paid services. Android SDK/ADB and export templates not found in the available workspace; APK was not exported or tested. Real historic data, real venue geometry, qualifying, visual race lights, and detailed wheel/rigid-body physics remain open.

## Original tracks, qualifying, offline import and Android preset (2026-12-21)
- Baseline: main e9a2a41c690e340c6ca9daa0c6b01f4d6f1bab94, PR #17 merged.
- Added original GT DOUBLE BEND and GT TECHNICAL layouts alongside GT OVAL; closed path geometry, road classification, AI tangent and length scale follow the selected track. Pit speed limiting applies to the separated lane, not the overlapping entry/exit main track.
- Added one-lap qualifying with independent AI timed runs and grid sorting by recorded best lap time, five start lights, vehicle recovery with invalid lap and 5s time penalty, all-driver session sector bests.
- Local test results: 12 Godot scripts passed, 360-frame fixed-60-FPS headless launch exited 0. Diagnostic physical-car lap tests: GT OVAL 20.156s, GT DOUBLE BEND 27.1197s, GT TECHNICAL 26.7984s. Synthetic AI/qualifying grid and recovery-related race-control regression checks passed. No claim of Android or manual driving validation.
- Local Python checks: SQLite independent schema, query, index, provenance and FK checks passed; new offline import fixture tests verified SHA-256, idempotency, NULL missing values and atomic conflict rollback. Actual historical data was not imported.
- Added provisional ARM64 Android preset, package org.formulagt.mobile, debug export target. No APK artifact or actual device test claimed.
- Android export attempted locally: godot --headless --path . --export-debug Android /tmp/FormulaGT-debug.apk. Godot rejected configuration because android_debug.apk/android_release.apk templates are missing, debug keystore is not configured, Java SDK setup is invalid, and Android platform-tools is missing. No APK generated and no external installation or paid services invoked.

## 2026-12-21 — Spa 2022 integration
- Source GLB: 161,370,096 bytes, SHA-256 e34248638810b3bd64b794075384e3e07a6d92969f71430524472dd63cd5c0b1; embedded attribution preserved.
- Godot 4.8 local headless editor imported the original GLB, then a refreshed scan and 360-frame fixed-60 launch completed without errors.
- Spa route regression passed: 500 route projections, road classification, 102.2 m elevation range, provisional pit location and one second of 240 Hz vehicle dynamics.
- Scope: approximate sampled ground, start/finish and pit geometry. No full-lap player validation, wall collisions, Android device/graphics/performance verification, or APK. GLB is local only because of the regular GitHub file size limit.
- Additional model-equipped integration test passed (actual Spa2022 scene attached, three AI, car starts on sampled road and accelerates to 13.1 m/s). The asset-free full regression suite also completed (13 Godot tests, 360 frames and two Python/SQLite checks).

## 2026-12-21 — Offline Spa asset distribution
- All 27 source parts uploaded as binary Git blobs; every Git SHA-1 matched a locally computed blob hash. Each part is no larger than 6,000,000 bytes.
- Fresh Godot editor project with no assembled GLB ran the enabled editor plugin and produced the original SHA-256 e34248638810b3bd64b794075384e3e07a6d92969f71430524472dd63cd5c0b1. A CLI reconstruction was independently byte-compared with the original (161,370,096 bytes); repeated installation verified the current file, and a damaged part was rejected without leaving a partial GLB.
- The first headless editor run may require a second import pass; the local validation runner invokes the offline CLI assembler before import. No LFS, release storage, external asset service or paid compute used. Android export and model performance remain unverified.

## 2026-12-22 — Fleet integration and automatic shift correction, PR #21

- Linux local Godot 4.8 stable 6b1d9928d, feature/fleet-drivetrain d154447253ef6560406368e8b7330a0c585a8ea1 against c178886. Reviewed by a separate agent. No cloud build or deployment.
- Reproduction using the first 2400 ticks of tests/powertrain_test.gd with the original main script and vehicle on layout 0, full throttle straight, including off-road travel. Old gear 3, 29.060 m/s, displayed 11500 RPM. Fixed gear 8, 52.105 m/s, 10353.2 RPM. This is a regression fixture, not a top speed measurement.
- Cold import hit the runner's 120 s timeout at Importing Scene. A partial asset-free copy also reported "Spa installer: missing or invalid manifest." Full checkout with all parts and timeout 480 godot --headless --editor --import --quit returned 0. Early fleet test parse error "Cannot infer the type of \"triangles\"" resolved with explicit int.
- bash tests/run_local_checks.sh exited 0 on the complete checkout. 16 Godot scripts, including Spa model (13.1 m/s), route (102.2 m elevation range), driven oval lap and AI pit. 360-frame fixed-60 headless launch and both SQLite/Python checks passed. No skipped scripts. git diff --cached --check clean.
- tests/fleet_test.gd exercised PLAYER, AI_1, AI_2 and AI_3 in the main scene. All four reported 1308 triangles each, vertex paint enabled and moving pivots. Player steering and flap checked. tests/powertrain_test.gd covers all ratios, cuts, downshifts, sideways speed, manual retention and reset. See docs/FLEET_AUDIT.md for inventory and next work.
- NOT TESTED on Android, browser, GPU, sustained performance or real vehicle data. No all-vehicle physics certification. Web garage assets unchanged.

## 2026-12-22 — Track-aware timing • PR #22

- fix/track-aware-fleet-timing faa51db0585ad00a53fc97c5953b5e481f91652c against b4579912. Local Linux Godot 4.8 stable. Independent static review found no blocking issues.
- godot --headless --script tests/fleet_timing_test.gd reproduced "SCRIPT ERROR: Assertion failed." on original Spa 1% gap at 40 m/s (0.065973 s). After the fix the same test passed with 1.753360 s. Verified four drivers, four layouts, low speed, separate reference speeds and layout snapshot.
- bash tests/run_local_checks.sh returned 0 with all 17 scripts including Spa integration, fixed-60 launch for 360 frames, SQLite and offline importer checks. git diff --cached --check clean. Estimates remain approximate. Hardware and browser NOT TESTED.

## 2026-12-22 — Player wheel reaction • PR #23

- feature/wheel-reaction 6265066a7b53b4627ac34e296c2bd44f713bd73d against cc4c8e7b. Linux Godot 4.8 stable headless. Independent review identified mixed-time slip and missing finite state checks, fixed and re-reviewed. No remaining critical findings in this scope.
- godot --headless --script tests/wheel_reaction_test.gd passed 81 passive single-patch energy/torque combinations over 120, 240 and 500 Hz, plus rolling, saturation, braking, airborne, split grip and reset checks. No whole-vehicle conservation claim.
- Supplemental fixed start (layout 0, position 0/0.494/−42, yaw 0, forward 15 m/s, initialized rolling speed 15/0.36 rad/s where supported, full brake to below 0.2 m/s at 240 Hz). Baseline 222 ticks and 6.885 m displacement, new 223 ticks and 6.935 m. The split-grip regression uses different initial conditions.
- bash tests/run_local_checks.sh exited 0. All 18 Godot scripts, including Spa (12.7 m/s), AI pit and driven laps on three original tracks, 360-frame fixed-60 launch and two Python checks passed. New 10 s full-throttle result 51.332 m/s in eighth, down from 52.105 with no wheel inertia. Simulated data only. git diff --cached --check clean.
- See docs/WHEEL_REACTION.md for model limits. AI torque integration, clutch, differential, thermal slip input and hardware validation remain open. Android and web NOT TESTED.

## 2026-12-22 — Godot 4.8 full Spa web build • PRs #24 and #25

- feature/godot-web-release 4e35dc7f77a08a24e9bc180c10f42b13c5e47a07 against f790fc65. Release branch release/godot-web 9293037d merged to gh-pages as 1d67bcd2, confined to godot/. Independent static review found no blocking issue. Root game unchanged.
- Confirmed original GLB SHA-256 e34248638810b3bd64b794075384e3e07a6d92969f71430524472dd63cd5c0b1. python3 tools/generate_spa_route.py assets/tracks/spa_2022.glb /tmp/fresh.json and cmp /tmp/fresh.json data/circuits/spa_route.json returned 0. Same approximate 7013.44 m path with one marking gap. No decimation or replacement track.
- Cold export initially reported "ETC2/ASTC texture compression is required for Web export" and missing debug template. Installed matching local Godot 4.8 nonthreaded templates and disabled optional mobile VRAM compression in Web preset. GLB images import directly at runtime.
- bash tools/build_web.sh returned 0. node tests/web_package_test.mjs on Node 24 validated WASM, shell syntax and all 27 original parts with a preload stub. Truncated data rejected. The package test requires an existing complete export. Local Playwright browser unavailable, remote browser could not reach localhost.
- bash tests/run_local_checks.sh returned 0 for 19 Godot scripts including new runtime GLTFDocument import (101 meshes and 1188763 triangles), Spa integration at 12.7 m/s, fixed 60 launch over 360 frames and two Python checks. No skipped tests. Android hardware NOT TESTED. Cold load and memory remain high, including about 220 MB of base RGBA texture data before mipmaps.
- GitHub Pages build and deployment run 50926235081 succeeded. Downloaded all 38 public files from https://titichot1345-cell.github.io/-Test-Formula-GT-Mobile-Racing/godot/ and verified SHA-256 against local release, including all 27 original Spa parts. Total 171,453,491 bytes. Public index also matched without a query string.
- Cloud browser reached the public game shell but reported "WebGL2 - Check web browser configuration and hardware support". No browser driving or Android runtime pass claimed. Use a WebGL 2 capable device for the next verification.

## 2026-12-30 — Virtual wheel touch ownership

- Linux, Godot 4.8 stable, headless. With the new test on 731f35a, `godot --headless --path . --script tests/wheel_touch_regression_test.gd` reported "Assertion failed: A stray finger stole the wheel".
- After the change, the wheel and touch-control scripts passed. `bash tests/run_local_checks.sh` exited 0 with 20 Godot scripts, a 360-frame fixed-60 launch and both Python database checks.
- The test drives the touch handler directly, including an independent pedal and focus loss. No physical touchscreen or Android export tested.
- Follow-up on f09a257 using synthetic Godot events through `_input` exposed "Invalid access to property or key 'pressure' on a base object of type 'InputEventScreenTouch'." The initial press registered no throttle. Defaulting to full pedal input on contact and reading pressure on drag produced 1.0, 0.45 and 0.0 for press, drag and release in a headless probe.
- Updated the regression to exercise touch, drag, simultaneous contacts and cancellation through the event handler. Repeated `bash tests/run_local_checks.sh` with Godot 4.8 stable on Linux, all 20 scripts, the 360-frame launch and both Python checks passed.

## 2026-12-30 — Controller shifts while editing touch controls

- Loaded the main scene on Linux with Godot 4.8 stable in headless mode. On 16bfb2b the new viewport input test failed at "Settings must suppress gear shifts".
- After the fix the scene released the held throttle, ignored a shoulder press in settings and during layout editing, and shifted normally after exiting. `bash tests/run_local_checks.sh` passed all 21 Godot scripts, a 360-frame launch and both Python checks.
- Used synthetic touch and controller events. No physical gamepad, touchscreen or Android export tested.

## 2026-12-31 — Controller disconnect and touch fallback

- On d7d103c the new headless test failed at "Missing pad must not disable a fresh brake press". Controller polling had been zeroing the pedals every frame while no pad was connected.
- In controller mode the touch wheel and pedals now remain usable without a pad. Device changes discard previous holds and keep the saved mode. Covered brake held across mode changes, dragging an old contact, steering and braking together, a simulated pad taking over and disconnecting, and fresh touch after release.
- Godot 4.8 stable on Linux. The focused regression and bash tests/run_local_checks.sh passed (22 Godot scripts, 360-frame launch, two Python checks). Synthetic axis, touch and device states only. No hardware calibration or Android run.
- Follow-up on 9893e72 exposed an unselected second pad enabling manual gear mode. Restricted shoulder events to the current driving device and checked that a stale press after disconnect is ignored. Both focused controller tests and all 22 Godot scripts, the 360-frame launch and the two Python checks passed again on Linux. Device IDs and inputs were simulated.

## 2026-12-31 — Switching controllers while an overlay is open

- On 68d07e4 a queued shoulder event from the old controller shifted before the first frame after closing settings. The focused regression failed at "The old pad cannot shift after closing settings".
- Connection changes now refresh device ownership even while axis polling is blocked. The replacement pad can shift immediately after closing settings. Plugging in a controller during layout editing leaves the edit contact intact.
- Linux, Godot 4.8 stable, headless. The focused test and bash tests/run_local_checks.sh passed (22 scripts, 360-frame launch, two Python checks). Synthetic connection signals and input only. No physical controller or Android run.
