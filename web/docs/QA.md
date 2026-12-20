# Phase 02 • 21 Dec 2026 • Spa visual guidance

Base 8379df71. Run npm run check, npm run test:browser and npm run test:dist with CHROMIUM set. All passed in Chromium 143 with 852×393 touch emulation. Set SHOTS to an existing directory to capture start and first braking zone in CPU and WebGL2. Both showed green on launch and yellow/red approaching La Source at the injected test speed of 65 m/s. Turning off Racing Line persisted after reload. The engine lab stays separate.

The suggested path uses smoothed curvature and a 3.65 m lateral bound. Green, amber and red mean accelerate, lift and brake. The estimated speed envelope uses 15 m/s² lateral and 24 m/s² braking scaled by the brake control. These are gameplay estimates, not surveyed telemetry. Automatic braking stays independent. All 7,004 metre samples passed bounds and wrapping checks. No claim of physical Android frame rate or optimal lap times.

# Phase 01 • 21 Dec 2026 • Foundation / QA

Node 24.24.0, Linux, Chromium 143.0.7499.0, mobile viewport 852×393. All eight source blobs matched the branch base before changes. Local npm ci with registry succeeded after offline ENOTCACHED. System Chromium wrapper lacked its executable, so CHROMIUM selected a temporary Chromium binary.

Initial build passed a filename check but crashed with Unexpected identifier 'type'. Vite inserted a module tag inside the bodyOrders comparison. Explicit head/body boundaries fixed injection. The test now compares the complete inline script and drives the output.

| Gate | Expected | Actual |
|---|---|---|
| A / npm run check | Type check and package relative entry, lazy chunks, WAV intact | PASS |
| C / test-physics.mjs | Sphere rests on floor | PASS fixture only, WASM initialization warning |
| D / test-drive.cjs | Driving, controls and timing stable | PASS |
| F / test-cpu.cjs | No bottom road gaps in sampled views | PASS 0/288, floating roots 0/8845 |
| F / npm run test:dist | Start and accelerate past 1 m/s at /race/ without external requests | PASS CPU and WebGL2 via SwiftShader |
| D / npm run test:browser | Straight mode and audio checks exit 0 | PASS |

B asset, E AI, G Android hardware, H performance, I release security and J release remain open. WebGL chunk 538.78 kB minified, 139.45 kB gzip. Check real sensors, GPU time and thermal stability before mobile signoff. No paid infrastructure or deployment.

## Clean run excerpts

```text
PASS stationary steering does not move the car sideways
PASS throttle accelerates and brake reduces speed to zero
PASS off-track car can recover and accelerate back toward the track
PASS sector timestamps and completed lap sectors remain finite and consistent
PASS touch wheel, manual shifts and wheel capture release work
PASS touch pedal release clears input and drag pressure stays analog
PASS keyboard and touch holds stay independent when either is released
PASS gamepad analog steering and trigger throttle are read in gamepad mode
PASS gamepad steering deadzone suppresses small stick drift
PASS gyro steering uses absolute orientation in portrait and landscape
PASS full lap saves and reloads a 10 m best-lap reference
PASS direction changes stay consistent at 30, 60 and 120 Hz
PASS barriers allow runoff, rebound on impact and release on both sides
PASS launch revs rise and all seven upshifts drop RPM at 30, 60 and 120 Hz
PASS manual downshift is rejected when the lower gear would over-rev
PASS 30 software 3D views across the circuit with finite projected coordinates
PASS CPU 2532 trees, min clearance 18.11 m
PASS WebGL 2600 trees, min clearance 16.05 m
PASS road corridor terrain clearance at 105060 points: min 2.16 max 5.84 p95 3.52 m
Road gaps at bottom of viewport: 0 / 288
Visible CPU tree roots above the terrain: 0 / 8845
PASS Spa circuit geometry, 20 grid slots and six sets of distance boards
PASS straight-road projections for all three cameras to 100 km
PASS terrain tiles preserve every cell, diagonal and shared normal
PASS track sections retain all original geometry
PASS uppermost bank height across triangle seams and overlaps
PASS all 2600 trees retain positions and ground contact in 24 bounded tiles
PASS 108 trees grounded on raised banks with unstretched trunks
PASS adaptive WebGL resolution degrades and recovers within device bounds
PASS chase cameras retain lateral inertia while cockpit stays attached
PASS Rapier gravity and ground contact
PASS nested Pages entry, classic loop, lazy renderers and engine audio
PASS separate straight, 8 gears, speed hold, brake, volume, isolation, camera, pause, reset, mobile controls and untouched Spa records
PASS engine-only monitoring and return to full mix
PASS nested production drive CPU
PASS nested production drive WebGL2
```
