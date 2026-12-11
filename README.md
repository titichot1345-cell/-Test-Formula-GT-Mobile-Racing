# Formula GT Mobile Racing (Godot 4)

## Tyre simulation foundation
- Data-driven C1-C5 dry compounds, Intermediate and Full Wet.
- Four independent wheel states (FL, FR, RL, RR).
- Per-wheel surface/core temperature, pressure response, age, wear and grip.
- Thermal/mechanical degradation indicators, graining and blistering.
- 23 circuit profiles with distinct abrasion, lateral-load, traction and braking multipliers.
- Rainfall/water-depth/drying model and compound-dependent wet grip/aquaplaning approximation.
- Pit service with configurable lane and tyre-change time.
- Telemetry summary API for future HUD and engineer integration.

## Run
Import `project.godot` in Godot 4 and run in landscape mode on Android or desktop.

## Data accuracy
JSON values are **gameplay tuning estimates**, not official Pirelli compound specifications, team tyre set-ups, FIA minimum pressures or measured circuit telemetry. C1-C5 identify a dry-compound hardness range; event allocations vary. Season/event-specific FIA sporting rules are not yet implemented.

## Limitations
This remains a simplified prototype, not a validated F1 vehicle/tyre engineering model. Wet-weather controls and road visuals, full damage events, AI strategy, undercut/overcut, Safety Car/VSC and season-specific FIA rules remain future work. Import/runtime and physical Android testing are still required; this commit has not been run in Godot here. All car/track assets are original placeholders.
