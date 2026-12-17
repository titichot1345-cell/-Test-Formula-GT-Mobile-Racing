# Phase 3 — Six-degree-of-freedom chassis foundation

## Coordinate convention
- Godot world axes: +X right, +Y up, -Z forward.
- Chassis pose is world position plus a world-from-body quaternion.
- Linear velocity and angular velocity are world-space vectors.
- Principal moments of inertia are diagonal body-frame values in kg*m^2.
- All forces are newtons, moments are newton-metres, distances are metres, and time is seconds.

## Implemented in this phase
- Independent chassis translation on X, Y and Z.
- Independent chassis rotation about X, Y and Z.
- World-space force and torque accumulation.
- Force-at-position torque using r cross F.
- Gravity, semi-implicit linear integration, body-frame Euler rigid-body rotational dynamics, gyroscopic coupling and quaternion pose integration.
- A headless test script for gravity, F/m acceleration, off-centre force torque and all three rotational axes.

## Not yet a complete vehicle simulator
This is a standalone rigid-body solver foundation. It is deliberately not wired into the live player scene yet. The existing game still uses its Phase 2 planar/track-following vehicle path until the next integration stage is implemented and tested.

Required follow-up work:
1. Four independent wheel contact points and suspension forces must apply force-at-position to this chassis state.
2. Road collision/contact sampling must provide surface height and normal. Current Spa route points are flat hand-authored approximations and are not survey-grade road geometry.
3. Tyre forces must be transformed from each steered wheel frame into world space and applied at each contact patch.
4. Aero forces and centres of pressure must apply both net force and moment.
5. Player visual pose and race progress must be derived from chassis world pose; track projection and pit-lane transitions need dedicated integration.
6. AI, VSC, timing, pit service, race control and touch controls must be regression-tested before replacing the existing movement path.

## Numerical policy
- Fixed physics tick remains 60 Hz in project.godot.
- The solver caps an individual integration step at 1/30 s; it does not silently subdivide a large step. Use fixed substeps in the caller if a future mode needs catch-up.
- Inertia values are generic configurable starting assumptions, not measured Formula 1 data.
- Tests are added but must be executed by Godot 4 before they can be marked as passed.
