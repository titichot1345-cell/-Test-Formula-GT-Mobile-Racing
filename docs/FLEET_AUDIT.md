# Formula GT engineering audit • 2026-12-22

Baseline c178886, Godot 4.8 stable 6b1d9928d, branch feature/fleet-drivetrain, PR #21.
The 126 tracked paths on main include no separate garage scene or model catalog. The four
entries below were discovered in main.gd registration and AI setup. Driver IDs are retained
as grid keys. Internal vehicle keys are introduced here. Manufacturer, model year and
specific chassis names are unknown for all four. Class is original Formula prototype.
The historical SQL schema, tyre presets, AI difficulty levels and test drivers are not cars.

| Grid ID / key | Driver / team | Baseline | New body / dynamics | Open per-entry work |
|---|---|---|---|---|
| PLAYER / gt | YOU / FORMULA GT | boxes and wheels | crimson, medium nose / sprung 6-DoF | clutch, differential, damage beyond tyre events |
| AI_1 / arrow | A. NOVA / BLUE ARROW | blue box | blue, narrow pods / low drag trim | validate braking and grip on entry, migrate kinematic solver |
| AI_2 / comet | M. VEGA / RED COMET | blue box | orange-red, wide pods / higher drag and acceleration | validate heat, traction and braking, migrate kinematic solver |
| AI_3 / silver | L. KAI / SILVERLINE | blue box | silver, intermediate pods / baseline trim | high-speed contact and stability, migrate kinematic solver |

Before this change three entries lacked a multi-part model and four lacked a separate catalog record.
Afterwards all four have procedural geometry, vertex paint and motion, no external texture maps.
All four are prototypes. One uses shared vehicle constants, three use simplified longitudinal
profiles. Zero have a complete independently validated physical profile. All lack detailed
cockpit internals, working suspension geometry, audio, driver/pit animation, structural damage,
LOD and measured mobile budgets. AI uses a shared tyre model and fixed steering input for wear.
Collision remains a player impulse and AI speed adjustment. Do not count four engineering sign-offs.

## Separate branches and provenance

The gh-pages index and codex/formula-web-dev web/index.html expose lite (Formula GT),
w11 (Mercedes F1 2020) and concept (Concept 2026 HD). These are three web selector keys,
not three proven additional chassis. web/garage.js loads and switches visual assets.
No import or change to these builds. All three profiles, model completeness and performance
are unverified here. Check original permissions for concept and the w11 page credit to
Kevin Love SketchFab (CC BY 4.0), including separate logo rights, before redistribution.
Open PRs #2, #3, #13, #14 overlap core and tyre work, #8 proposes another player visual,
#7 and #11 concern web/startup, #5 covers standards. Reconcile before integration.
Other branch-only experiments have not been exhaustively deduplicated.
New geometry uses Godot primitives only. Repository code is MIT. See assets/tracks/README.md
for separate Spa provenance and approximate route. No third-party vehicle file added.

## Runtime architecture

```mermaid
flowchart TD
  A[Fleet entries] --> B[Race registration and grid]
  A --> C[AI trim and strategy]
  A --> D[Procedural mesh builder]
  E[Chassis forward velocity] --> F[Powertrain]
  F --> G[Drive limiter and rear contact forces]
  G --> E
  F --> H[Gear and RPM HUD]
  E --> I[Visual pose]
  C --> I
  D --> I
```

- vehicles/fleet.gd holds identity, appearance and AI calibration. Add a unique key and
  entry with skill and trim for an AI, then extend grid tests and check start spacing.
  main.gd validates saved qualifying order against all IDs. Player selection remains fixed.
- FleetVisual builds a single static body surface, four instances of a shared wheel mesh
  and a separate flap. Width, nose and rake vary on a common spec layout with 2.84 m
  wheelbase and 1.72 m track matching the existing player contact offsets. Metres, +Y up, -Z forward.
- For AI, fleet pose estimates rolling angle by subtracting forward speed times simulated elapsed
  seconds divided by 0.36 m. Front yaw follows player steer or AI heading change using
  atan(wheelbase times heading change / distance) with sign conversion. Player DRS drives
  flap angle. AI uses no-slip visuals. Player angles now follow the [wheel solver](WHEEL_REACTION.md).
- AI trim (a,b,k) sets acceleration (throttle a − brake b − k v²) times existing grip.
  Units are m/s², m/s² and 1/m. Blue trades acceleration for lower resistance,
  red trades efficiency for stronger acceleration and braking, silver retains baseline.
  Skill still governs target pace. These are estimated simulation parameters.
- FormulaGTPowertrain takes forward m/s and gear 1–8. RPM = 1100 + max(0,v) × ratio × 185.
  Automatic shifts one step at 7600/3200 RPM. The HUD and limiter use the same proxy.
  Drive multiplier = clamp((12500 − RPM)/1500,0,1). Ratios and constants are inherited
  gameplay estimates. Manual shifts remain independent. This resolves the old unreachable
  33 m/s shift while retaining the existing power approximation. No torque map or differential.

## Next dependencies

1. Validate wheel angular momentum, brake lock and combined slip against the existing
   spring contacts and gyroscopic integrator. Test torque sign, energy and timestep sensitivity
   before enabling per-vehicle driveline maps. Add load-sensitive tyre and aero balance tests.
2. Verify track normals, wall contacts and pit ramps. PR #22 corrects running intervals that assumed
   a 42 m circle even on Spa. AI may apply lane motion twice. Preserve measured finish gaps.
3. Extend one-lap qualifying and races with practice and restarts. Connect flags to events,
   improve strategy, weather and damage. Add a garage backed by validated profiles.
4. Instrument repeated standings sorts, route queries and four mesh builds before optimizing.
   Add replay and telemetry export beyond the current dashboard. Measure Android CPU/GPU,
   memory, thermal and input stability. Compatibility rendering and an Android preset exist.
   Godot Web export, Android device and release validation remain separate gates.

Run bash tests/run_local_checks.sh. On a slow cold import run godot --headless --editor --import --quit
first after python3 tools/install_spa_asset.py. See tests/fleet_test.gd and
tests/powertrain_test.gd for the new checks and QA_LOG.md for actual results.

## Track-aware timing • PR #22

FormulaGTTrack → RaceManager.configure → _split_seconds → RaceDashboard standings.
Select the layout before configuring the session. Live gap uses the leader and interval
uses the immediately preceding car. Both use max(0, progress difference in laps) times
the captured lap distance in metres divided by max(5 m/s, reference speed). This
low-speed floor is the inherited simulation estimate. The two noncircular test layouts
still use nominal oval length. Finished pairs use finish seconds plus penalties.
tests/fleet_timing_test.gd covers all four IDs on all four layouts across the lap boundary,
low speed and isolation from later layout changes. The race control and race manager
checks cover penalties and measured finishes.

Integration constraints for the wheel phase: #14 targets #13's branch, #13 was not
reported mergeable against main during this audit, and #3 targets the older Phase 1
architecture. Compare state and units before adopting their parts. Never add a second
set of spring forces on top of the live compliant contacts. #8 targets fix/web-spa-trial.
