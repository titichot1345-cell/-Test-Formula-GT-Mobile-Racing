# Phase 3 — Four-wheel tyre force model

## Scope

This phase adds a separate force-generation layer for FL / FR / RL / RR. The existing TyreManager remains responsible for compound selection, temperature, pressure, wear, damage and its per-wheel grip multiplier. This model consumes that grip as an input; it does not replace the existing thermal / degradation system.

The solver is intentionally not wired into scripts/main.gd in this phase. It consumes the four-corner suspension outputs introduced in Phase 2 and returns chassis forces / moments for a later integration task.

## Model

For each wheel:

- Longitudinal slip ratio uses tyre circumferential speed and forward road speed, with a low-speed denominator floor.
- Slip angle is computed from the wheel-frame lateral velocity and longitudinal travel direction.
- Longitudinal and lateral slip states use separate first-order relaxation lengths. The response is distance-based and does not jump instantly to steady state.
- Cornering / traction stiffness scales with normal load.
- The friction coefficient follows a sub-linear load-sensitivity exponent. A higher vertical load increases total capacity, but less than proportionally.
- Longitudinal and lateral requests are combined inside a friction ellipse. The resulting force cannot exceed the available friction capacity.
- The steered tyre axes are projected onto the road-contact tangent plane. Forces are applied at the suspension contact point and converted into a body-space chassis moment.
- The longitudinal contact force also exposes an equal-and-opposite wheel reaction torque for a future wheel-spin integrator.

The baseline equations are an original, deliberately compact approximation:

\[
\kappa = \frac{R\omega - V_x}{\max(|V_x|, V_{\min})}
\]

\[
\alpha = \operatorname{atan2}(s V_y, \max(|V_x|, V_{\min}))
\]

\[
\mu(F_z) = \mu_0 \left(\frac{F_z}{F_{z,\mathrm{ref}}}\right)^{p-1}
\]

\[
F_{x,0}=C_\kappa \left(\frac{F_z}{F_{z,\mathrm{ref}}}\right)^p \kappa_{\mathrm{relaxed}}
\]

\[
F_{y,0}=-C_\alpha \left(\frac{F_z}{F_{z,\mathrm{ref}}}\right)^p
\tan(\alpha_{\mathrm{relaxed}})
\]

The combined-slip scale is:

\[
\lambda = \min\left(1,
\frac{1}{\sqrt{(F_{x,0}/(\mu F_z))^2+(F_{y,0}/(\mu F_z))^2}}
\right)
\]

and the applied forces are \(F_x=\lambda F_{x,0}\), \(F_y=\lambda F_{y,0}\).

## Coordinate contract

- Chassis convention follows Phase 1: +X right, +Y up, -Z forward.
- Positive longitudinal speed / wheel surface speed means forward.
- Positive lateral speed means motion to vehicle-right.
- Positive slip angle therefore produces a force toward vehicle-left.
- Positive steering angle rotates the tyre heading toward vehicle-left.
- FormulaGTWheelSuspensionState.normal_load_n, contact_normal_world, contact_point_world_m, is_grounded and surface_grip_multiplier are read from Phase 2.
- The caller maps TyreManager.wheels[wheel_id]["grip"] to FormulaGTTyreKinematics.tyre_grip_multiplier. The tyre solver does not mutate TyreManager state.

## Files

- systems/physics/config/formula_gt_tyre_config.gd
- systems/physics/core/formula_gt_tyre_kinematics.gd
- systems/physics/core/formula_gt_tyre_runtime_state.gd
- systems/physics/tyres/formula_gt_four_wheel_tyre_model.gd
- tests/physics_tyre_force_smoke_test.gd

## Validation

Command:

\`godot --headless --path . --script res://tests/physics_tyre_force_smoke_test.gd\`

The test covers free rolling, traction / braking sign, lateral force direction, combined-slip saturation, load sensitivity, relaxation response, airborne contact and banked-road force projection.

Godot parser/runtime and Android tests must be run in a Godot-enabled environment. A source commit or a Python equation check is not evidence that the GDScript runtime passed.

## Known limitations

- This is a transparent load-sensitive slip / friction-ellipse approximation, not a calibrated Pacejka Magic Formula or a validated brush tyre.
- It does not yet integrate wheel angular acceleration, drive torque, brake torque, differential behaviour, camber thrust, pneumatic trail, aligning moment, tyre carcass deformation or individual tread temperatures.
- Wheel-frame velocities and angular speeds are supplied by the caller; chassis point-velocity and steering / suspension geometry coupling are not yet wired.
- Contact normals and points still come from the separate ground-query provider, which is not implemented in this phase.
- All baseline coefficients are tuning placeholders. They are not official FIA, Pirelli, team, CAD or measured telemetry values.
- Main-scene integration, closed-loop vehicle handling calibration and mobile performance profiling remain future work.

## Provenance and cost

This module is independently written for Formula GT. No LibreCorsa source, assets or distinctive interface elements are included. No paid tools, services, APIs, cloud compute or metered Actions workflows were used.
