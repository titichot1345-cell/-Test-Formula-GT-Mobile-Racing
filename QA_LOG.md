# Formula GT Mobile Racing — QA and Tool Usage Log

Updated: 2026-12-12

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


## 2026-12-12 — AI race-progress and startup fix
- Created isolated branch `fix/runtime-ai-race-progress` from `feature/godot-free-f1-data-import`.
- Static inspection found an undeclared `trace_manager` identifier in `scripts/main.gd`; the declared field is `race_manager`. Updated those references.
- AI previously wrapped its progress into the range 0–1 every lap, so RaceManager could not detect AI lap completions. Added cumulative `race_progress` while retaining normalized track progress for circuit sampling and VSC sector checks.
- RaceManager gap/interval estimates previously multiplied progress difference by a hard-coded `TAU * 42.0`. Added a configurable circuit length and wired it to the active Spa circuit length.
- Updated README to resolve contradictory statements about whether AI opponents exist.
- Godot runtime, smoke tests and Android device validation remain NOT RUN. No claim of runtime success is made.


## 2026-12-12 — Phase 1 core vehicle-physics foundation
- Created isolated branch `feature/phase1-core-vehicle-physics` from `fix/runtime-ai-race-progress`; the source branch remains unchanged.
- Re-inspected the live branch contents before editing.
- Fixed the startup identifier mismatch in `scripts/main.gd`: all initialization references now use the declared `race_manager` member rather than the undeclared `trace_manager`.
- Added `systems/physics/vehicle_config.gd`, `vehicle_state.gd`, `tyre_force_model.gd` and `vehicle_dynamics.gd`.
- Routed player longitudinal speed calculation through VehicleDynamics, using the existing TyreManager grip output. Kept the existing steering controls, track-following position, pit flow, AI and race management integration.
- Added telemetry for lateral acceleration, front/rear slip angles, aerodynamic downforce and total vertical load.
- Added `tests/vehicle_physics_test.gd` for acceleration, braking, slip-angle, wheel-load and combined-slip checks.
- Set the project physics tick rate explicitly to 60 Hz.
- Static source review only. Godot parser/runtime, smoke tests and Android device tests are NOT RUN in this environment. No runtime or performance success is claimed.
- Known limitation: this phase uses a 2-axle bicycle model and a hybrid track-following visual path. It is not yet a full 4-wheel suspension/rigid-body F1 simulator. Further work must integrate wheel-specific suspension, tyre forces and vehicle pose without replacing existing race systems.

- Follow-up static review: synchronized VehicleState speed after the existing pit-lane/service overrides so the model does not carry stale speed through a stationary service phase.
- Execution environment check: no `godot` or `godot4` executable is available in the connected shell; GDScript parsing and test execution therefore remain NOT RUN.


## 2026-12-12 — Phase 2 four-wheel suspension and tyre-force integration
- Created isolated branch feature/phase2-four-wheel-suspension from feature/phase1-core-vehicle-physics; Phase 1 and its earlier source branch remain unchanged.
- Added systems/physics/suspension_model.gd with four independent spring/damper states, travel limits, static wheel loads, longitudinal load transfer, lateral load transfer and aerodynamic-load contribution.
- Expanded VehicleState with per-wheel suspension compression/velocity, wheel angular speed, slip ratio, slip angle and force channels.
- Expanded VehicleConfig with per-axle suspension parameters and wheel rotational/tyre stiffness parameters.
- Replaced the two-axle force calculation with an individual four-wheel model. Each wheel calculates local speed, slip angle, slip ratio, tyre force constrained by a combined-friction limit, wheel torque response and its contribution to chassis force/yaw moment.
- Connected lateral velocity to track-relative lateral position and visual heading offset. Existing touch controls, TyreManager lifecycle, AI, race manager, pit routing and race control remain in place.
- Added tests/four_wheel_vehicle_test.gd for static load distribution, load transfer, suspension travel bounds, acceleration, braking, slip response and per-wheel friction limits.
- Static review only. Godot parser/runtime, new and existing smoke tests, and Android device validation are NOT RUN. No pass claim is made.
- Known limitations: the suspension response is a simplified quarter-car spring/damper approximation; chassis vertical/pitch/roll body motion, unsprung masses, bump stops, anti-roll bars as explicit forces, tyre relaxation, road surface collision sampling and fully unconstrained 6-DoF pose are not yet implemented. TyreManager grip currently scales all four wheels equally rather than passing each wheel's individual grip state.


## 2026-12-12 — Phase 3 six-DoF rigid-body foundation
- Created isolated branch `feature/phase3-six-dof-foundation` from Phase 2 commit `b29a9fb89c44428f4d0a4672fadabae30652a2dc`. Phase 1, Phase 2 and `main` remain unchanged.
- Added `systems/physics/rigid_body_6dof_state.gd` for world position, quaternion orientation, world linear/angular velocity and force/torque accumulators.
- Added `systems/physics/rigid_body_6dof_solver.gd` for gravity, force and moment accumulation, force-at-position torque, semi-implicit linear integration, body-frame principal inertia, gyroscopic coupling and quaternion orientation integration.
- Added configurable principal chassis inertia to `VehicleConfig` and documented the Godot coordinate convention (+X right, +Y up, -Z forward).
- Added `tests/rigid_body_6dof_test.gd` for gravity, F/m acceleration, offset-force angular response and rotational response about all three axes.
- This is a standalone 6-DoF foundation; it is NOT yet integrated into `scripts/main.gd` and does NOT yet provide wheel-ground contact, suspension forces applied to the body, road collision, aerodynamic moments or unconstrained race progress.
- Static review only. Godot parser/runtime and all test scripts remain NOT RUN. Android device test NOT RUN. No claim of successful runtime validation is made.
- No paid service, cloud machine, CI workflow or paid API was used.
