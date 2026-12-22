# AI speed profile — Phase 2

## Purpose

Estimate a safe target speed from the active track path ahead of the AI vehicle. This is an original, configurable gameplay model; its defaults are not measured Formula 1 performance data.

## Algorithm

1. Sample the active FormulaGTTrack path over a configurable look-ahead horizon.
2. Estimate local curvature from the angle between path tangents around each sample.
3. Calculate a corner-speed ceiling using a configurable lateral-acceleration limit and grip scale.
4. Propagate braking constraints backward from each upcoming sample using the kinematic stopping relation:
   v_allowed = sqrt(v_corner^2 + 2 * a_brake * distance).
5. Select the lowest allowed speed as the controller's target. This makes the AI reduce speed before the corner rather than waiting until it reaches the corner.

## Tunable parameters

- Lateral acceleration limit: 12.0 m/s² (initial gameplay estimate).
- Braking deceleration: 18.0 m/s² (initial gameplay estimate).
- Look-ahead horizon: 90 m.
- Sample spacing: 3 m.
- Grip scale is supplied by the caller and clamped to a conservative supported range.
- The controller refreshes the sampled profile every 50 ms (20 Hz) while the chassis still advances at the existing 240 Hz simulation step, reducing per-frame allocations and path queries on mobile.
- A zero target speed is valid and produces a braking target; negative speeds and invalid grip inputs are rejected.

These values must be calibrated against the project's own vehicle model and validated on every track. They must not be described as official FIA, Pirelli, or real-car measurements.

## Integration

ai/ai_physics_controller.gd evaluates this profile before calculating throttle and brake. The profile is kept as a separate class so it can be tested independently and later receive track surface, tyre, weather and damage inputs without mixing path planning with vehicle integration.

## Validation

Run tests/ai_speed_profile_test.gd and the full local check script. Validate dry/wet grip scales, all built-in layouts and Spa, and compare braking points and corner speeds against telemetry from the current vehicle simulation. Tune only from repeatable measurements.
