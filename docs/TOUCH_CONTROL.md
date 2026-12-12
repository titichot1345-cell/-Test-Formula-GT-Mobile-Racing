# Touch Control System — Formula GT Mobile Racing

## Scope
Android-first touch controls for Godot 4. The system supports wheel drag, left/right buttons, device tilt, multi-touch throttle/brake, DRS, ERS, pit limiter, gear shift taps, adjustable steering assist, and a user-editable saved layout.

## Files
- `systems/input/touch_control.gd`: touch input router, UI drawing, multi-touch tracking, settings and layout persistence.
- `tests/touch_control_smoke_test.gd`: headless logic smoke test.
- `scripts/main.gd`: connects the touch state to the existing player movement/force model.

## Controls
- Touch EDIT to enter/leave layout edit mode, then drag a control to reposition it. Positions are saved to `user://touch_controls.cfg`.
- Touch the mode control to cycle WHEEL → BUTTONS → TILT.
- Touch ASSIST to cycle steering assistance from 0% to 100%.
- Hold THROTTLE and/or BRAKE while steering with another finger. Separate touch indices are tracked, so concurrent inputs are supported.
- DRS, ERS and PIT are toggle controls. G+ and G- request manual gear changes; AUTO/MAN switches automatic/manual shifting.

## Physics integration
The current project uses a custom Node3D kinematic-style movement model in `scripts/main.gd`, not a RigidBody3D/VehicleBody3D chassis. Touch inputs feed the existing throttle force, brake force, steering/yaw and speed-cap calculations. DRS/ERS are gameplay approximations and must not be described as FIA-accurate energy/aero simulation.

## Verification
Run:
```sh
godot --headless --path . --script res://tests/touch_control_smoke_test.gd
```
Then open the project in Godot 4 and test on a landscape Android device. The headless test does not validate real touch hardware, screen safe areas, accelerometer axis calibration, frame pacing, or Android export.


## Monoposto-inspired controls (independent implementation)
- Five input modes: on-screen steering wheel, directional buttons, accelerometer tilt, gyroscope steering, and gamepad controller.
- A Driving Controls panel adjusts steering sensitivity, accelerator pressure, brake pressure, steering helper, anti-spin, and pedal slide sensitivity.
- Touch pressure is used when Android reports it. If pressure is zero/unavailable, a regular touch is treated as a full press.
- Controller mode reads the left stick and analog triggers; shoulder buttons shift gears. Android controller mapping varies by hardware.
- Preferences and custom layout are stored in the same local settings file.
- Haptics provide a short track-limit warning. Android export requires the VIBRATE permission.
- Accelerometer and gyroscope project settings are enabled. Sensor axis and sign still need calibration on the actual landscape device.
- No Monoposto game code, artwork, assets, or exact screen layout are copied.
