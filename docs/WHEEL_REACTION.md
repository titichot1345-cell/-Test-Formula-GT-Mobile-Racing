# Player wheel reaction • PR #23

FormulaGTVehicle.step → wheel_rotation.step (FL, FR, RL, RR) → body force at each offset.
The wheel angle is read by FleetPose. Call vehicle.reset_at for a stationary spawn.
The four corner objects are allocated once. The existing contact springs, tyre thermal
state and lateral slip angle dictionary remain the source of normal load, grip and wear.
AI vehicles continue to use kinematic trims. No new spring or full tyre model is enabled.

## Inputs, assumptions and units

The existing controller requests rear drive and front/rear braking in newtons.
Positive angular velocity rolls toward −Z. Radius r = 0.36 m matches the modeled tyre.
Axial inertia I = 1.4 kg m² is an estimated simulation parameter. The effective mass
m = chassis mass / 4 approximates simultaneous contact response. Neither value is
measured. Pass the substep in seconds, patch longitudinal speed v in m/s, lateral
demand and road capacity in N. Vehicle.step validates the timestep and corner inputs.
Keep the existing 240 Hz clock for gameplay.

## Contact model

1. Advance free angular speed by drive torque times dt / I. Brake torque capacity
   includes fade and rolling resistance. Engine power demand uses the larger of
   mean rear rim speed and forward speed with the original low-speed floor.
2. Trial locked impulse J = −m v. If brake capacity cannot hold it, subtract the
   available braking angular step in the predicted rotation direction. For this
   provisional free speed w solve J = (r w − v) / (1/m + r²/I) to match rim and
   road after impulse. Limit the vector (J/dt, lateral demand) by available grip.
3. Use the same limited Fx for chassis force and wheel reaction torque −r Fx.
   Apply braking toward zero without reversing the wheel. Signed brake_nm includes
   rolling resistance. Update I α = drive_nm + reaction_nm + brake_nm and integrate
   angle with the average angular speed. No road reaction while airborne.
4. For diagnostics use predicted patch speed v' = v + Fx dt/m and slip ratio
   (r ω − v') / max(1 m/s, |v'|). In vehicle.wheels each corner exposes omega
   (rad/s), alpha (rad/s²), angle (rad), signed torques (N m), loaded flag,
   force (forward/right N) and slip_ratio. Wheel loads remain in vehicle.wheel_loads.
   Visual rotation uses the opposite sign around local +X.

## Boundaries and checks

This estimates rolling constraint forces. It omits tyre relaxation, unsprung motion,
shaft compliance, differential, clutch and engine inertia. RPM still follows chassis
speed. There is no full chassis-plus-wheel energy proof. Angular momentum can change
discontinuously during pit immobilization or recovery. Brake heat is estimated.
Next couple shaft speed via clutch and differential and validate longitudinal slip
against tyre heat before using it in wear. Do not add the alternative PR #14 forces twice.

Run godot --headless --script tests/wheel_reaction_test.gd after import. It checks
isolated drive-free energy and torque balance, split grip, combined capacity, lock,
airborne rotation, reset, invalid inputs and a vehicle stop. Powertrain, fleet,
Spa and driven circuit checks run with bash tests/run_local_checks.sh.
