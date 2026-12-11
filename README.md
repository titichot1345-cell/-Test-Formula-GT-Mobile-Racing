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
