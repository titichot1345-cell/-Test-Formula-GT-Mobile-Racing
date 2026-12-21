# Formula GT — Phase 2: Four-Corner Suspension

Status: independent implementation branch; Godot runtime validation pending.

## Purpose

Add a four-corner suspension foundation that produces an independently tracked normal-load and support-force result for each tyre. The solver is designed to feed the Phase 1 chassis state and integrator, but does not yet change the main racing scene.

## Research method

Public racing-simulator architecture and published engineering references were studied to identify requirements: separate per-wheel states, load transfer under acceleration, road-normal contact data, damper response, and explicit validation. The Formula GT implementation, interfaces, code, coefficients and tests are newly authored. No LibreCorsa source code, data files, assets, UI or distinctive code structure were copied.

## Components

- `FormulaGTSuspensionConfig`: vehicle mass, geometry, static axle balance, aerodynamic load balance, spring/damper coefficients, compression travel and bump-stop parameters.
- `FormulaGTWheelSuspensionState`: per-corner compression, compression velocity, target and supported normal load, contact state, surface metadata and force application point.
- `FormulaGTGroundContactSample`: data-only ground-query result containing contact point, normal, surface identifier and grip multiplier.
- `FormulaGTFourCornerSuspension`: calculates static and dynamic load targets, advances each spring/damper response, and aggregates force and body torque for the chassis solver.

## Conventions

- Wheel order is fixed: FL, FR, RL, RR.
- Body axes are +X right, +Y up and -Z forward.
- Positive longitudinal acceleration transfers load rearward; braking transfers load forward.
- Positive body-X lateral acceleration transfers load to the left-side wheels.
- Units are SI: m, s, kg, N and N·m.
- The force result is expressed in world coordinates; its moment is expressed in chassis body coordinates.

## Load model

The target axle loads include static weight distribution, longitudinal load transfer and front/rear aerodynamic balance. Lateral transfer is distributed between the axles by the configured front roll-stiffness share. Per-wheel target loads are kept non-negative and total vertical load is conserved.

Each corner has a spring/damper response:

`m_c \ddot{x} = F_{target} - kx - c\dot{x} - F_{bump}`

A progressive bump-stop contribution engages near the end of configured compression travel. The four corner responses are integrated with internal substeps no larger than 1/240 s. The force output is clipped by actual ground-contact availability; an airborne wheel cannot produce tyre normal load.

## Deliberate limits

This phase is a four-corner load and suspension-response foundation, not a complete double-wishbone or push-rod kinematic model. It does not yet solve unsprung-mass trajectories, suspension-arm geometry, camber/toe change, explicit anti-roll-bar link forces, contact-patch sampling, tyre combined slip, wheel rotation, chassis-road collision or a fully integrated 6-DoF race vehicle. Road normals and surface metadata are accepted from a separate ground-query provider.

Coefficients are generic simulation starting values. They are not FIA, Pirelli, team or measured vehicle data.

## Validation gates

- Static wheel loads sum to vehicle weight.
- Braking and acceleration move axle load in the expected direction.
- Lateral acceleration transfers load to the expected outside side.
- Aerodynamic load is conserved and split by configured aero balance.
- Four damped corner states converge toward static support.
- Travel bounds are respected.
- Airborne wheels produce zero normal load.
- Banked contact normals affect the direction of support force.
- Android, GPU, scene integration and physical handling validation remain separate release gates.

Run from the repository root:

```sh
godot --headless --path . --script res://tests/physics_suspension_smoke_test.gd
```
