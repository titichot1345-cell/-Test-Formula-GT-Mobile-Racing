# Formula GT Physics Kernel — Phase 1

Status: Phase 1 kernel and live Phase 2 compliant-contact prototype, locally validated on Godot 4.8.

## Purpose

Build an original vehicle-simulation foundation for Formula GT Mobile Racing. Public racing simulators may be studied to understand subsystem boundaries, numerical methods and validation practices. Formula GT's implementation, data structures, tests and assets are developed independently; third-party source code and game assets are not copied into this project.

## Research findings translated into our own requirements

The LibreCorsa public architecture and physics-validation documentation provide useful reference points for questions to investigate:

- Simulation time must not depend on the rendering frame rate.
- A vehicle needs six chassis degrees of freedom: three translations and three rotations.
- Ground contact, suspension, tyres, aerodynamics and powertrain should exchange forces through explicit interfaces.
- Each wheel needs its own contact and load state; a single aggregate grip value is insufficient for a detailed model.
- Numerical validation should be repeatable and separated from claims of real-car accuracy.

These are engineering requirements and design observations, not copied implementation. Formula GT will choose its own equations, interfaces, code, coefficients and test fixtures.

## Coordinate system and units

- World/body axes: +X right, +Y up, -Z forward.
- Length: metres (m).
- Time: seconds (s).
- Mass: kilograms (kg).
- Force: newtons (N).
- Torque: newton-metres (N·m).
- Linear velocity / acceleration: m/s and m/s².
- Angular velocity / acceleration: rad/s and rad/s².
- Chassis orientation: quaternion mapping body-space vectors into world space.
- Chassis angular velocity and inertia: body-space coordinates.

## Phase 1 implementation

### Fixed-step clock

The clock uses an accumulator so simulation ticks are independent of rendering frequency. The initial target is 240 Hz (4.167 ms per tick), configurable at runtime. This is a candidate mobile baseline, not a measured optimum. The next calibration step must profile 120, 240 and 500 Hz on the target Android hardware.

The scheduler has a configurable maximum number of simulation steps per rendered frame. It retains unprocessed simulation time and exposes a backlog flag instead of silently skipping simulation ticks. Excess wall-clock delta above the configured frame clamp is counted in the discarded wall-time diagnostic and made visible.

A caller may pass zero elapsed time to drain an existing backlog. After a true application suspend/resume, the host should decide explicitly whether to reset the clock or catch up; it must not silently interpret a long pause as normal gameplay time.

### Six-degree-of-freedom chassis integrator

The initial chassis kernel integrates world-space translation and body-space rotation. It uses semi-implicit Euler translation, principal-axis inertia and the rigid-body gyroscopic term. Force-at-offset helpers convert body-space forces into world-space force and body-space torque about the centre of mass. Quaternion orientation is integrated using the average body angular velocity over the step and normalized after each update.

The kernel deliberately does not yet include wheel contact, suspension, tyre forces, aerodynamic maps, powertrain, collision resolution or integration with the current oval-track prototype. Those will be added as separate stages with their own tests.

## Planned subsystem boundaries

1. **Ground query:** query multiple points under each tyre and return contact height, normal and surface material.
2. **Wheel / suspension:** independently solve each wheel's unsprung motion and suspension geometry; return forces at chassis hardpoints.
3. **Tyre contact:** resolve longitudinal/lateral combined slip, load sensitivity, relaxation, temperature, pressure, wear and water effects.
4. **Aerodynamics:** calculate drag, downforce, balance, yaw/sideslip forces and ground-clearance effects from configurable maps.
5. **Powertrain / brakes:** deliver axle torque, gear changes, differential response, engine limits, regenerative energy and brake temperature.
6. **Chassis integration:** aggregate all contact, aerodynamic and drivetrain forces and moments, then advance the 6-DoF state.
7. **Vehicle presentation:** render interpolated state separately from the authoritative simulation state.
8. **Validation:** analytic unit tests first, then time-step convergence, frame-rate parity, telemetry comparison and Android profiling.

## Validation gates

- Analytic checks: F = m·a, gravity, torque = r × F, angular response about each body axis, quaternion normalization.
- Scheduler checks: equal simulated time at different render rates, bounded work per frame, visible backlog, explicit wall-time clamp accounting.
- Numerical checks: compare 120 / 240 / 500 Hz trajectories and confirm convergence before choosing production tick rate.
- Integration checks: one wheel at a time, then four-wheel contact, then suspension/tyre feedback loops.
- Device checks: sustained frame time, thermal behaviour, memory, input latency and Android touch/sensor behaviour.

No physical coefficients in this phase are presented as official FIA, Pirelli or team engineering data.

## Study references

- LibreCorsa architecture overview: https://github.com/librecorsa/librecorsa/blob/main/docs/ARCHITECTURE.md
- LibreCorsa physics validation approach: https://github.com/librecorsa/librecorsa/blob/main/docs/physics/README.md
- General rigid-body dynamics reference: https://ocw.mit.edu/courses/2-003sc-engineering-dynamics-fall-2011/

## Phase 2 live integration (2026-12-21)

FormulaGTVehicle drives the player car at 240 Hz. Its four patch offsets are fixed to the sprung chassis with spring/damper support against a flat plane, combined longitudinal/lateral friction limits, per-wheel load and slip telemetry, bounded drive power/gear/RPM, brake fade and temperature estimates, aero drag and downforce, and capsule-style obstacle impulses against kinematic AI. FormulaGTTrack supplies road/grass/pit classification. The initial analytic kernel tests remain in place, alongside a driven clean-lap test and AI pit-entry/service/exit test. The model is not a measured or homologated race-car model; independent unsprung mass and detailed wheel torque/rotation dynamics, actual suspension geometry and reciprocal collision solving remain to be implemented and profiled on Android.
