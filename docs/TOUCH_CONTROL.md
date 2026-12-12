# Touch Control System — Formula GT Mobile Racing

## Included controls
- Steering input: virtual wheel, directional buttons, accelerometer tilt, gyroscope steering, or gamepad.
- Pedals: multi-touch throttle and brake; touch pressure is read when the device reports a pressure value. Zero or unavailable pressure falls back to a normal full press.
- Gamepad: left stick steering, analog triggers for pedals, shoulder buttons for gear changes. Android controller axis mapping must be checked on the target controller.
- Race functions: DRS, ERS, pit limiter, manual/automatic gearbox.
- Driving options: steering sensitivity, accelerator pressure, brake pressure, steering helper, anti-spin and pedal response sensitivity.
- Custom HUD layout: touch EDIT, drag controls to new positions, then leave edit mode. Layout and options are saved locally in user://touch_controls.cfg.
- Optional vibration warning when leaving the track. The Android export preset must include the VIBRATE permission.

## Files
- systems/input/touch_control.gd — control surface, input routing, settings and layout persistence.
- scripts/main.gd — forwards analog controls to the player's force calculation and tyre simulation.
- tests/touch_control_smoke_test.gd — headless logic smoke test.
- project.godot — enables accelerometer and gyroscope input.

## Physics and accuracy notes
The current player vehicle is a custom Node3D movement model, not a RigidBody3D or VehicleBody3D chassis. Pedal values feed the current engine/brake force calculation and the tyre update function. Anti-spin is a simplified gameplay engine-force reduction, not a validated wheel-slip traction-control model. DRS and ERS are gameplay approximations and do not reproduce FIA activation zones, energy harvesting or deployment rules.

The modes and options are independently implemented using publicly described mobile racing control concepts. No Monoposto code, assets, or exact screen design are included.

## Test
Run from the repository root with Godot 4:
```sh
godot --headless --path . --script res://tests/touch_control_smoke_test.gd
```
Then test touch multi-input, sensor axes, controller mapping, landscape safe areas, vibration permission and Android performance on the target phone. The headless test does not replace device testing.
