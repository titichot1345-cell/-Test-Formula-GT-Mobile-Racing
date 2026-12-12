# Formula GT Mobile Racing (Godot 4)
## Tyre simulation modules
- Seven data-driven compounds and four independent wheel states.
- Per-wheel surface/core temperature, pressure, age, wear, grip and degradation.
- 23 circuit stress profiles, weather/water model and aquaplaning approximation.
- Pit service, telemetry HUD, in-game weather and circuit cycling.
- Damage event API, AI tyre-management heuristics and strategy recommendations.
- Smoke test: `godot --headless --path . --script res://tests/tyre_system_smoke_test.gd`.

## Accuracy
Tyre and circuit parameters are gameplay estimates, not official Pirelli engineering data or measured telemetry. FIA season rules remain an unverified template until checked against official season/event documents.

## Limitations
The current game has no opponent-car simulation, so AI strategy is a reusable module and not yet attached to racing opponents. Weather changes the tyre simulation but rain visuals and wet-road rendering are not implemented. This is not a validated F1 vehicle model. Godot runtime and physical Android tests are still required.

## Live timing and telemetry dashboard
- Toggle the LIVE panel during a session; timing, onboard, sector, telemetry, delta, pit strategy and race-control views are available.
- Timing and sector records are calculated from the player's actual in-game lap progression and timer.
- Tyre telemetry reads the four live wheel states from TyreManager.
- The current prototype is single-player: opponent gaps, AI positions and intervals are intentionally marked unavailable until opponent cars exist.
- DRS, ERS, engine/brake temperature, pit window and remaining race distance are not simulated yet and are marked N/A rather than fabricated.
- Race-control state is exposed through RaceControlManager; green is the initial session state. Yellow/red flags, penalties and pit closure require game events to call its API.
- Mobile dashboard uses anchored panels and a LIVE toggle. Runtime layout and orientation still require testing on Android.

## Race manager and AI opponents (initial integration)
- RaceManager tracks race state, configured lap count, registered drivers, lap completion, finish order, retirements and standings.
- Three AI cars spawn with distinct target paces and follow the oval using the existing TyreManager and WeatherManager classes.
- Timing Tower reads shared RaceManager standings. Gap and interval are estimated from track-progress distance and the speed of the car ahead.
- AI profiles currently differ in target pace; overtaking, pit strategy, DRS and ERS are not implemented yet.
- Smoke test: godot --headless --path . --script res://tests/race_manager_smoke_test.gd
- The smoke test has not been run in this environment; Godot runtime validation is required.


## Android touch control system
- TouchControl supports multi-touch steering, throttle and brake, plus wheel/button/tilt steering modes.
- User-editable control positions persist locally in `user://touch_controls.cfg`.
- Adjustable steering assistance, manual/automatic gear mode, DRS, ERS and pit limiter controls are integrated with the player's movement model.
- DRS and ERS effects are gameplay approximations, not a validated aerodynamic or FIA energy-recovery simulation.
- Test: `godot --headless --path . --script res://tests/touch_control_smoke_test.gd`.
- Android touch hardware, accelerometer calibration, safe-area layout and performance still require device testing.


## Monoposto-inspired driving controls
- Five input modes: virtual wheel, directional buttons, accelerometer tilt, gyroscope and gamepad.
- Adjustable steering sensitivity, accelerator/brake pressure, steering helper, anti-spin and pedal slide response.
- Analog gamepad stick/triggers and shoulder gear shifts; Android mapping must be validated on the target controller.
- Custom control layout and driving settings persist locally.
- Optional haptic track-limit warning requires Android VIBRATE permission.
- The mechanics and UI are independently implemented; no Monoposto code or assets are included.
