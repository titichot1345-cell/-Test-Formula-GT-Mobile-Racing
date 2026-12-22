# Physics-driven AI controller — Phase 1

Status: isolated controller prototype; not yet connected to the live race grid.

## Objective

Create an original AI control path that drives the same sprung 6-DoF vehicle model used by the player. The controller must command throttle, brake and steering; it must not directly increment vehicle speed or teleport the chassis along the racing line.

## Implementation

- `ai/ai_physics_controller.gd` owns a `FormulaGTVehicle` instance and exposes a fixed-step `step()` method.
- A pure-pursuit target is sampled ahead on the active `FormulaGTTrack` line. Lookahead distance grows with speed and is bounded to avoid unbounded path queries.
- Steering is derived from target position in chassis-local coordinates and clamped to the vehicle's existing steering limit.
- The track-aware speed profile samples curvature up to 90 m ahead, estimates corner-speed limits, and propagates braking constraints backward from upcoming corners.
- The profile accepts the current average tyre grip as an input; its lateral-acceleration and braking values remain explicit gameplay estimates, not measured real-world data.
- A proportional speed controller produces bounded throttle and brake commands from the profiled target speed.
- The existing `TyreManager` updates per-wheel grip using the previous chassis contact loads and slip estimates. Those wheel-specific grip values are passed to the same `FormulaGTVehicle.step()` used by the player.
- Progress is projected from the simulated chassis position after each successful physics step.

## Important boundaries

This is an isolated first milestone. Existing `AIOpponent.update_ai()` remains the production race-grid path until the controller passes track-by-track validation and is integrated behind a controlled migration. Do not claim the live AI fleet is physics-driven yet.

The current vehicle model still uses documented gameplay estimates, a fixed ground contact model and unresolved unsprung-mass/differential details. The controller does not add new claims about real Formula car data. It must be benchmarked at the existing 240 Hz fixed timestep before any tick-rate change.

## Validation

The regression script checks bounded controls, finite chassis state, successful fixed-step simulation, forward movement and rejection of an invalid zero timestep:

`tests/ai_physics_controller_test.gd`

Run the repository's full local gate:

`bash tests/run_local_checks.sh`

Also validate the controller on the oval and Spa layouts, at multiple lanes and target speeds, with dry and wet tyre presets. Record lap time, track departure, steering saturation, wheel loads, tyre state and CPU time. Do not promote it to the live AI grid until those tests pass and player-versus-AI contact is reviewed.

## Next integration stage

1. Compare controller laps against the existing kinematic AI baseline.
2. Add track-aware speed profiles and braking-distance constraints.
3. Add safe pit entry/service/exit using the existing race and pit managers.
4. Migrate one AI opponent first; retain a rollback switch.
5. Migrate the remaining fleet only after regression and mobile performance gates pass.
