# LibreCorsa Technical Study and Original Formula GT Integration Plan

**Status:** Research baseline and implementation specification  
**Target:** Formula GT Mobile Racing (Godot 4)  
**Reference project:** https://github.com/librecorsa/librecorsa  
**Rule:** Study public architecture and engineering concepts; independently implement original code and use only assets with verified rights.

## 1. Executive summary

LibreCorsa is a browser-based racing simulator built with Next.js, React and Three.js. Its public documentation describes a fixed-step 6-DOF vehicle simulation, thermal tyres, suspension and aero models, race AI, race control, track-data pipelines, telemetry, replay, multiplayer and mobile-aware rendering.

Formula GT already has several substantial foundations: a 240 Hz simulation clock, a sprung 6-DOF player vehicle with four compliant contact patches, combined tyre forces, weather and seven tyre compounds, pit-lane service, race timing/control, AI opponents, telemetry, touch/controller input and regression tests. The main opportunity is not to replace these systems wholesale. It is to improve their physical consistency, connect AI to the same vehicle dynamics, formalize track/race data, and establish measurable validation.

**Important:** LibreCorsa's 500 Hz rate is not automatically the correct target for a mobile Godot game. Keep the existing 240 Hz baseline until deterministic tests and device profiling show whether a higher or lower rate improves accuracy without unacceptable CPU load or thermal throttling.

## 2. What was studied in LibreCorsa

Primary public references:
- Architecture: https://github.com/librecorsa/librecorsa/blob/main/docs/ARCHITECTURE.md
- Feature catalogue: https://github.com/librecorsa/librecorsa/blob/main/docs/FEATURES.md
- Physics validation report: https://github.com/librecorsa/librecorsa/blob/main/docs/physics/README.md
- Performance and mobile requirements: https://github.com/librecorsa/librecorsa/blob/main/docs/PERFORMANCE.md
- Track pipeline: https://github.com/librecorsa/librecorsa/blob/main/docs/PORTING-TRACKS.md
- Repository contribution and verification process: https://github.com/librecorsa/librecorsa/blob/main/CONTRIBUTING.md
- Credits and asset licensing: https://github.com/librecorsa/librecorsa/blob/main/CREDITS.md
- Source repository: https://github.com/librecorsa/librecorsa

### 2.1 Simulation architecture

LibreCorsa separates the rendering/game shell from the simulation runtime. The documented default uses a Web Worker for physics, plain-data messages between simulation and presentation, a main-thread shadow/mirror state, and interpolation/extrapolation for rendering. Physics continues independently of the frame-rate cap.

**Transferable design principle:** Formula GT should separate simulation state from scene nodes and HUD state. Godot scene objects should present the simulation, not become the authoritative source of physics truth. Use a deterministic fixed-step simulation core and publish copied state snapshots to rendering/UI. Heavy AI planning and track preprocessing may run on worker threads only where thread safety is explicit.

### 2.2 Vehicle dynamics

The documented LibreCorsa model includes:
- Six-degree-of-freedom chassis motion.
- Multiple ground samples per tyre contact patch.
- Suspension geometry and load transfer.
- Combined longitudinal/lateral tyre forces and load sensitivity.
- Tyre transient response, temperature, pressure and wear.
- Brake thermal response and differential/drivetrain behavior.
- Ride-height-sensitive aerodynamic forces and dirty-air effects.
- Surface-specific grip and wet-road behavior.

**Transferable design principle:** Build a layered vehicle model with explicit inputs, state, forces and outputs. Validate each layer independently before coupling more complexity. Do not add a detailed suspension or tyre subsystem merely because it exists in the reference; add it only when its inputs, units, stability and test coverage are established.

### 2.3 Tyre and weather simulation

LibreCorsa documents a three-band tread with three thermal layers per band, inflation-gas state, pressure changes, wear, transient carcass response, combined slip, wet grip and aquaplaning behavior. It also models surface water, drying, track evolution and weather-dependent tyre strategy.

**Transferable design principle:** Formula GT's seven compounds and current wheel temperature/pressure/wear fields should become a coherent tyre state model. Every change in grip must have a traceable cause: load, slip, temperature, pressure, wear, water and surface type. Do not invent real Pirelli/FIA values; use clearly labelled estimates until measured or licensed data is available.

### 2.4 AI driving and racecraft

LibreCorsa separates speed planning along a circuit, racing-line/path following, traffic occupancy and local avoidance, racecraft decisions such as overlap/corner ownership/passing/defending/yielding, and race-field orchestration.

The documented AI driver uses a target-speed profile and path-following/yaw-rate control. Racecraft is a separate decision layer rather than one large steering heuristic.

**Transferable design principle:** Formula GT should separate AI intent from vehicle actuation. AI decides a target line, target speed and racecraft action; the same vehicle controller and tyre limits then determine what the car can physically do. Avoid directly setting AI position or speed as the long-term driving solution.

### 2.5 Circuit data and pipeline

LibreCorsa uses structured circuit data alongside visual models. Its circuit metadata includes layouts, sectors, pit lane, grid, cameras, track limits, surface data and sampled racing lines. It documents conversion and Blender authoring pipelines.

**Transferable design principle:** Formula GT should move away from scattered track-specific constants toward a versioned track schema. The visual GLB and physics/navigation data must be separate but share a documented coordinate system and provenance record.

### 2.6 Race systems and player features

The reference documents qualifying, race starts, pit stops, race rules, flags, penalties, VSC, weather strategy, telemetry, ghosts, replays, career and multiplayer.

**Transferable design principle:** Complete and verify the offline race loop before adding online infrastructure or large career features. Race control must react to real simulation events rather than display disconnected labels.

### 2.7 Rendering and mobile performance

LibreCorsa documents adaptive graphics quality, mobile defaults, compressed textures, reduced texture budgets, frame pacing and independent physics timing. Its own performance guide warns that browser, GPU, memory and device limits materially affect results.

**Transferable design principle:** Formula GT should have measured Low/Medium/High mobile profiles, texture and memory budgets, LODs, batched repeated geometry, asynchronous asset loading, adaptive resolution and sustained-session thermal tests. A high-detail track that causes a mobile browser or Android process to close is not a successful mobile build.

### 2.8 Verification philosophy

LibreCorsa documents automated checks for physics, vehicle models, tyres, race sessions, telemetry and input. Its physics report distinguishes direct real-car telemetry comparisons from reference-data comparisons and engineering plausibility bands.

**Transferable design principle:** Formula GT must label every parameter by provenance: measured telemetry, licensed specification, derived value, or gameplay estimate. Synthetic tests are useful but must never be presented as real-car validation.

## 3. Formula GT baseline and gaps

Based on the current project README, QA log and fleet audit:

### Already present
- Godot 4 project with a fixed 240 Hz simulation clock.
- Sprung 6-DOF player model and four compliant wheel/contact states.
- Combined tyre forces and aerodynamic forces.
- Seven data-driven tyre compounds, wheel temperature/pressure/age/wear and weather/water model.
- Three AI opponents with pace profiles, traffic-aware lane changes, tyre strategy and pit stops.
- Pit lane, service bay, pit limiter and tyre replacement.
- Lap timing, track-limit invalidation, penalties and a prototype VSC.
- Telemetry dashboard, sectors, lap delta and reference-lap trace.
- Five control modes and local settings persistence.
- Smoke/regression scripts and headless validation.

### Confirmed limitations to address
- AI remains kinematically guided; player/AI contact is not a reciprocal full rigid-body solution.
- AI does not yet use the same full vehicle dynamics/controller as the player.
- Detailed suspension hardpoint geometry, separate unsprung wheel masses, differential and measured engine/aero/tyre maps remain incomplete.
- Some temperature and performance values remain estimates.
- Track profiles and route/pit mappings still include provisional or track-specific assumptions.
- Race regulations, flags, penalties and qualifying remain prototype-level rather than a complete series rules implementation.
- Android export and actual target-device performance/input validation are not yet proven by the documented test results.
- The Spa scene is a large asset; cold-load memory and sustained mobile performance require special validation.

## 4. Original Formula GT architecture to build

Use original Godot/GDScript modules. Do not port LibreCorsa TypeScript files or reproduce its exact source structure.

    FormulaGT/
      core/
        simulation_clock.gd
        simulation_snapshot.gd
        simulation_config.gd
      physics/
        vehicle_body_6dof.gd
        wheel_contact_solver.gd
        suspension_model.gd
        tyre_force_model.gd
        tyre_thermal_model.gd
        brake_model.gd
        drivetrain_model.gd
        differential_model.gd
        aero_model.gd
        surface_query.gd
      ai/
        track_speed_profile.gd
        racing_line_follower.gd
        traffic_occupancy.gd
        local_path_planner.gd
        racecraft_decision.gd
        ai_vehicle_controller.gd
      track/
        track_schema.gd
        track_sample.gd
        surface_zones.gd
        pit_lane_data.gd
        track_validation.gd
      race/
        session_state_machine.gd
        race_rules_config.gd
        race_control_events.gd
        penalty_ledger.gd
        pit_strategy.gd
      telemetry/
        telemetry_channels.gd
        lap_delta.gd
        replay_recorder.gd
      presentation/
        vehicle_visual_sync.gd
        adaptive_quality.gd
        mobile_budget.gd
    tests/
      physics/
      tyres/
      ai/
      race/
      tracks/
      mobile/

This is a target architecture, not a mandate to create empty files in one large commit. Integrate one verified subsystem at a time and retain existing project APIs until migration tests pass.

## 5. Prioritized implementation roadmap

### P0 — Stability and truthful baselines
1. Create a deterministic physics regression suite for 240 Hz integration, energy drift, wheel angular momentum, brake lock, combined slip and collision response.
2. Record parameter provenance and units for every active car profile.
3. Verify track normals, contact queries, walls, pit entry/exit and track limits on each supported layout.
4. Establish a repeatable headless race benchmark with fixed seed, fixed inputs and a machine-readable report.
5. Preserve the current playable build while all new work is on isolated branches.

**Acceptance:** repeated fixed-seed runs produce bounded, documented differences; no NaN/Inf state; no unexplained energy growth; every failure identifies the subsystem and test case.

### P1 — Physics core and tyres
1. Refactor the current player solver into a reusable vehicle simulation interface.
2. Make contact, wheel angular speed, tyre force, suspension load and chassis reaction a single documented force pipeline.
3. Validate combined-slip force limits, braking lock/release, wheel spin, load transfer and timestep sensitivity.
4. Add tyre thermal/pressure coupling incrementally; retain the existing simpler model as a fallback.
5. Add drivetrain and differential only after wheel torque and energy accounting are tested.
6. Add aero maps and ride-height sensitivity only when car-specific data has provenance.

**Acceptance:** tests cover straight-line acceleration, coast-down, constant-radius cornering, braking, combined corner/brake, kerb crossing, wet grip and recovery from loss of grip.

### P1 — Physics-driven AI
1. Generate a speed profile from curvature, surface grip, vehicle limits and braking capability.
2. Follow a sampled racing line with bounded steering/yaw control.
3. Add traffic occupancy and side-lane availability.
4. Add racecraft state decisions: follow, attack, defend, yield, avoid hazard, pit.
5. Feed AI commands through the same physical vehicle model as the player.
6. Use a reduced-rate or simplified AI solver on mobile only after equivalence and stability tests.

**Acceptance:** AI stays within track limits, brakes before corners, avoids stationary hazards, does not overlap illegally, can pass only when feasible, and cannot gain speed by teleporting or bypassing tyre limits.

### P1 — Track data pipeline
1. Define a versioned JSON/Resource schema for centerline samples, left/right boundaries, elevation, banking, normals, sectors, grid, pit lane, surfaces, track limits and racing line.
2. Add schema validation and coordinate-system checks.
3. Separate render meshes from physics colliders and route samples.
4. Build a Blender export/import validation script.
5. Store source, creator, licence, attribution and content hash for every external asset.

**Acceptance:** every track passes route continuity, width, elevation, normal, pit-route, grid-spacing and collider checks before it can be selected in a race.

### P1 — Race control and strategy
1. Formalize session states and legal transitions.
2. Connect yellow/VSC/SC/red-flag/blue-flag events to actual incidents and track zones.
3. Unify player and AI pit entry, speed limiting, service and exit validation.
4. Make penalties event-based and auditable.
5. Add strategy inputs from tyre wear, temperature, water, remaining laps and pit loss.

**Acceptance:** scripted incidents produce the expected state, flag, speed control, penalty and classification; every event is recorded with simulation time and reason.

### P2 — Telemetry, replay and presentation
1. Standardize telemetry channels and units.
2. Record deterministic input/state snapshots for replay and ghost comparison.
3. Add sector and lap analysis from measured simulation samples.
4. Add cockpit/chase camera refinement, audio layers and car damage visuals.
5. Add career and multiplayer only after the offline race loop is stable.

### P0/P1 mobile performance gate
- Keep physics timing independent of render FPS.
- Profile 30/60 FPS rendering and 240 Hz physics on the actual Android device.
- Measure CPU frame time, GPU frame time, RAM, texture memory, loading time and thermal throttling.
- Add Low/Medium/High presets, LODs, MultiMesh batching, compressed textures and asynchronous loading.
- Stress-test a complete race, not only a short editor launch.
- The Spa GLB cold-load path must be measured separately due to its documented large source size.

## 6. Licensing and originality rules

LibreCorsa's code repository is AGPL-3.0. Its assets have individual licences; the public credits explicitly distinguish assets usable under Creative Commons from assets used only with permission or rights reserved.

For Formula GT:
- Do not copy/paste LibreCorsa source code into the current project.
- Reimplement engineering concepts independently in GDScript with our own interfaces, names, data structures and tests.
- Keep Formula GT's existing project licence unless the project owner deliberately chooses otherwise after reviewing legal implications.
- Do not reuse LibreCorsa cars, circuits, audio, textures, liveries, logos or data unless the exact asset's licence permits this use and all conditions are met.
- Keep a provenance record for every external model, sound, texture, track and reference dataset.
- Do not claim official FIA/Pirelli/F1 accuracy without traceable, permitted source data and validation.

## 7. Work discipline

- One branch and one focused PR per subsystem.
- No broad rewrites or unrelated file edits.
- Keep the current playable baseline.
- Run relevant tests before marking a task complete.
- Record engine version, device, test command, output and known limitations.
- Do not merge a PR just because static inspection passes.
- No paid APIs, paid assets or paid services without explicit approval.

## 8. Suggested first implementation sequence

1. P0 physics and track validation report.
2. Reusable vehicle-simulation interface while preserving current player behavior.
3. Physics-driven AI prototype for one opponent on one test layout.
4. Traffic/racecraft planner and AI-to-AI/player interaction.
5. Track schema migration for one original test circuit, then Spa after validation.
6. Tyre and drivetrain fidelity upgrades.
7. Race-control completeness and mobile performance optimization.

**Decision:** The first engineering milestone should be physics-driven AI on top of a validated shared vehicle core, not a blind attempt to reproduce LibreCorsa's entire feature list. Formula GT already has meaningful player physics and race systems; the largest structural difference is that the reference's AI cars use its vehicle simulation while Formula GT's AI is still kinematically guided.
