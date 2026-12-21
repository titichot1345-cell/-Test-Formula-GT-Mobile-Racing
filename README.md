# Formula GT Mobile Racing (Godot 4)

An original open-wheel mobile racing prototype on a circular test track. The code uses gameplay estimates, not official F1/Pirelli engineering data or measured telemetry.

## Current playable systems

- Five-lap race with three AI opponents, three-second starting countdown, fixed-step 240 Hz simulation clock, standings, finish order, estimated running gaps and measured finish-time gaps, and restart.
- Planar player driving model, adjustable steering assist, traction-control approximation, automatic/manual gears, DRS drag reduction, ERS energy and pit limiter.
- AI has different paces, smooth traffic-aware lane changes, following-speed control, tyre-saving heuristics and weather/wear-based pit stops. Basic player/AI proximity contact applies separation, speed loss and tyre damage.
- Seven data-driven compounds and four wheel states: surface/core temperature, pressure, age, wear, grip and degradation. Shared weather/water model, 23 circuit stress profiles and a tyre strategy recommendation.
- Pit service is a stationary countdown near the start line; compounds are fitted only after service completes. This is not a physical pit lane.
- Lap timing checks forward progression and track limits; an invalid lap does not count. Race-control display reports track-limit warnings and race-state flags.
- Dashboard: standings, live pedals/DRS/ERS, sectors, tyre telemetry, completed-lap delta, position-matched live reference-lap delta (101 samples), and pit strategy.
- Five control modes: virtual wheel, buttons, accelerometer, gyroscope and gamepad. Local layout/settings persistence, analogue pedal values, optional haptics, focus-loss input clearing.
- Track curb instances are batched using MultiMesh and HUD refreshes at about 10 Hz.

## Running and testing locally (free)

Use Godot 4 and Python 3. No paid services or cloud CI are needed.

```sh
bash tests/run_local_checks.sh
```

This imports the project, runs all Godot smoke/regression scripts, checks a 360-frame fixed-60-FPS headless launch, and independently builds and validates both SQLite schema variants. The wrapper checks log errors as well as exit status because a GDScript assertion can be printed even when the process exits with code zero.

Keyboard: W/up for throttle, S/down for brake, A/left and D/right for steering. Mobile controls are on screen. Use LIVE to inspect telemetry and RESTART to reload the session.

## Known limitations / next development

- The 240 Hz clock now drives the planar prototype, but the separate 6-DoF chassis integrator is **not** the game's live vehicle model. Ground contact, suspension, tyre force curves, collision shapes, drivetrain torque and validated aero must be developed and tested before switching to it.
- AI lane changes and proximity contact are simplified. Full collision physics, advanced overtaking tactics, pit entry/exit lane geometry, qualifying, visual grid lights, and full race-control event/penalty rules remain unimplemented.
- Circuit selection changes tyre stress profiles, not physical track geometry; weather affects grip but rain visuals are not implemented.
- Position-matched reference trace uses the prototype's oval progress; shared all-driver sector bests are not implemented. Running gaps/intervals are estimates; classified finish gaps are measured by the simulation clock. DRS/ERS are gameplay approximations, not FIA-compliant zone/energy rules.
- Android export and actual device controls, orientation, controller calibration, frame rate, safe areas and haptics still require testing. No APK release or Android test is claimed.
- The F1 database schema is independently validated locally, but real 2023 data import and provenance verification are separate work. Never treat simulated fixtures as historical data.
- Existing SQLite CI workflow's modular glob includes the master schema; the local Python validator explicitly excludes it. CI workflow changes or runs are deferred pending quota verification.

See QA_LOG.md for dated test results and TOOLING_POLICY.md for mandatory free-only constraints.
