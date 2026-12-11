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


## Historical race archive (first data integration)
- A built-in JSON data reader is integrated at `systems/data/formula_gt_historical_data.gd`.
- The LIVE dashboard now includes an ARCHIVE page for the Bahrain Grand Prix 2023 Round 1 classification.
- Data is loaded from `res://data/formula_gt/` using Godot's built-in FileAccess and JSON APIs; no SQLite plugin or paid add-on is required.
- Current archive coverage is one event only. Race, qualifying and pit-stop data are marked PARTIALLY_VERIFIED because the completed audit checked consistency against source API responses rather than complete independent official verification.
- Smoke test command: `godot --headless --path . --script res://tests/historical_data_smoke_test.gd`.
- This environment does not have the Godot executable, so this smoke test must still be run in Godot 4 on the project device before calling the integration runtime-tested.

## Android export note for JSON data
- The historical archive uses `FileAccess.get_file_as_string()` to read plain JSON files.
- Before exporting an APK, make sure the Android export preset includes these non-resource files. Use an export mode that includes all project files or add `*.json` to the non-resource export filter.
- The Godot editor can read these files during development even when an export preset would omit them. Confirm the files are present in the exported package before treating an APK build as data-tested.
