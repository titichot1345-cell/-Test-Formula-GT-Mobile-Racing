# Race Control + Spa + Pit Stop — Phase 1 Project Audit

Audit target: `2fefc0f24ca5403557249f8eb4577a88fdc4dd9b` on `feature/godot-free-f1-data-import`  
Engine target: Godot 4 / GDScript; Android-first.  
Status: source inspection only. No Godot runtime, headless parse, or Android device test was available during this audit.

## Existing architecture (reused; not replaced)

| Area | Existing file/class | Current behaviour and limitation |
|---|---|---|
| Main simulation | `scripts/main.gd` | Builds a circular track with radius 42 m, moves the player using a simplified kinematic model, advances weather/timing/race state, and creates three AI opponents. |
| Race state | `systems/race_management/race_manager.gd` — `RaceManager` | Owns race states, driver entries, standings, lap completion, elapsed time and retirement. States include GRID, FORMATION LAP, RACING, SAFETY CAR, VIRTUAL SAFETY CAR, RED FLAG and FINISHED. |
| Race control | `systems/race_control/race_control_manager.gd` — `RaceControlManager` | Existing global flag/status holder and signal. It currently accepts GREEN, YELLOW, DOUBLE YELLOW, RED, SAFETY CAR, VIRTUAL SAFETY CAR and CHEQUERED; it has no sector/driver-scoped flag model or event history. |
| AI | `ai/ai_opponent.gd` — `AIOpponent` | AI advances on the same circular mathematical path, with simple target-speed caps for Safety Car/VSC. It does not follow a physical Safety Car, enforce sector delta, or run a full pit route. |
| Timing | `systems/timing/race_timing_manager.gd` — `RaceTimingManager` | Uses angular progress and equal thirds for sectors. It is not yet circuit-sector aware. |
| Pit | `systems/pit_system/pit_stop_manager.gd` — `PitStopManager` | Current `service()` immediately changes tyres and adds fixed pit-lane + stationary time. No pit entry, speed control, pit-box alignment, crew phases, release check or pit exit path. |
| HUD | `systems/dashboard/race_dashboard.gd` — `RaceDashboard` | Has a RACE CTRL and PIT screen, but reads the current global status and fixed pit-stop result. |
| Historical SQL | `F1_MODERN_DATABASE/schema/14_pit_stops.sql`, `15_weather_and_race_control.sql` | Existing `pit_stops`, `race_control_events`, `penalties`, and `weather_samples` tables. The pit schema distinguishes stationary duration from pit-lane duration. |
| Season rules | `data/regulations/season_rules_template.json` | 2026 template is deliberately unverified and leaves rule values null. |
| Circuit data | `data/circuits/circuit_tyre_profiles.json` | Tyre profiles only; no track spline, pit lane or control-point geometry. |

## Key findings

1. The current playable track is a circular prototype, not Spa-Francorchamps. Changing tyre profile names does not change track geometry.
2. Existing race-control states should remain the central state source. New flag scopes, incident events and VSC/Safety Car details must extend it.
3. Existing timing sectors are equal thirds of a circle. Spa sectors and marshalling sectors must be independent, circuit-authored data.
4. Existing AI is not on a shared physical vehicle controller: it advances progress analytically while the player uses a separate kinematic movement block. Full shared physics is a later integration task.
5. Existing pit stop is an instant time penalty. It cannot be called a physical pit stop until the car follows a pit route and passes pit entry, speed-limit, box, service, release and pit-exit states.
6. SQL already has basic event and pit-stop tables. Extend with migrations; do not recreate historical records or overwrite source data.
7. Existing archive data is a single partially verified Bahrain 2023 event. It is not Spa data and must not be presented as such.

## Spa source-grounded facts and data boundary

The available 2026 Belgian GP circuit-map search result identifies corners 1–19, marshal-post labels, FIA light panels 01–22, and circuit-control/straight-mode markings. A separate Spa track-safety map identifies pit entry near the final corner/T19 area and pit exit near T1. The FIA WEC circuit map reports a 7.004 km circuit centreline and pit-in/pit-out distances, but it is not an F1-specific pit-lane timing source.

These sources are suitable for an initial inventory, not for manufacturing precise game coordinates. The Spa JSON therefore stores source-backed identifiers and explicitly marks geometric coordinates, exact marshalling-sector boundaries, Safety Car lines and pit-box positions as requiring digitisation/verification from the applicable F1 event drawing. No normalized progress fractions or invented coordinates are supplied.

## Next implementation slices

- Slice A: sector/driver-scoped flags and append-only race-control event records; keep `RaceControlManager` as the existing authority.
- Slice B: circuit data loader and Spa track spline/sector/control-point geometry, digitised from an F1-specific circuit drawing before enabling physics.
- Slice C: pit state machine with route traversal and separately measured pit-lane transit and stationary service time.
- Slice D: VSC minimum-time checks per configured marshalling sector and both Safety Car lines.
- Slice E: physical Safety Car path/queue controller, red-flag suspension and distinct resumption procedure.
- Slice F: database migration, HUD and scenario tests.

## Validation status

- Repository tree and named source files inspected on the target branch.
- Existing system relationships identified from source.
- No GDScript parser or Godot runtime test executed.
- No Android build or performance test executed.
- Spa geometry is intentionally incomplete; do not switch the current playable circuit to Spa until the track spline and pit route are verified.


## Phase 2 implementation update — Spa player pit route

Implementation branch: `feature/godot-free-f1-data-import`.

The player pit workflow now has these source-level states:
`IDLE → APPROACH → PIT_LANE → BOX → SERVICE → EXIT → IDLE`.

- The PIT STOP control requests a stop; it no longer performs an instant tyre change.
- The player continues on the Spa main route until the prototype pit-entry progress threshold, then follows the separate pit-lane polyline.
- Pit-lane speed is capped at 22.22 m/s (80 km/h) in this prototype. This is a configurable placeholder and must be checked against the relevant season/event sporting regulations before being described as an FIA-verified limit.
- The player stops at a pit-box progress marker, waits for a 2.5-second prototype service phase, then follows the pit-lane exit path back to the circuit.
- Tyre compound and wear are updated at service completion, not at the moment the button is pressed.
- The race clock and lap timer continue while physically traversing the pit lane and during stationary service. Pit duration is measured from pit-lane entry through pit exit; the approach before the pit-entry line is not counted.
- The RACE CTRL state remains separate from the pit state. The PIT dashboard now exposes the active pit phase and prototype speed limit.

### Phase 2 limitations (must remain explicit)

- Pit-entry progress, pit-box progress and the hand-authored pit polyline are gameplay approximations, not digitised F1 Spa coordinates.
- Pit-box marker position and pit-lane connection have not been validated against the applicable official F1 event drawing.
- No pit crew animations, wheel-gun choreography, release-light logic, unsafe-release detection, double-stack queue, pit-lane traffic, pit closure enforcement, or AI pit strategy is implemented yet.
- The 2.5-second stationary service duration is a prototype constant, not a claim about real-world F1 pit-stop performance.
- The 80 km/h cap is a prototype value pending season-specific regulation verification.
- Godot 4 parser/runtime and Android device tests have not been run in this environment. The added smoke test is source only until executed in Godot.


## VSC per-marshalling-sector timing — prototype implementation

A modular `VSCSectorManager` has been added and connected to the player, AI opponents, Race Control state transitions, and a new VSC dashboard tab.

Implemented:
- VSC activation starts per-driver sector timing; GREEN ends the VSC and logs the end event.
- Each car maintains its own current sector, elapsed time, live delta against the configured minimum-time profile, previous-sector delta, and early-crossing counter.
- The player and AI receive a dynamically calculated speed cap based on remaining sector distance and remaining minimum time.
- Sector crossings, delta warnings, and VSC start/end are recorded in a simulation event log with monotonic timestamps and `SIMULATED_APPROXIMATION` provenance.
- The VSC dashboard shows current sector, elapsed/minimum time, live delta, calculated speed cap, previous-sector delta and early-crossing count.

Important data boundary:
- The first Spa prototype uses 12 equal-distance progress segments named `SPA-MSEC-01` through `SPA-MSEC-12`. They are not claimed to match FIA marshalling-sector boundaries.
- Minimum times are generated from the gameplay route length divided by a configurable 32 m/s reference speed. They are simulation targets, not official FIA ECU minimum-time values.
- The official 2026 Spa circuit map has marshal posts and light panels, but exact VSC sector boundaries and event-specific minimum-time values have not yet been digitised or verified.
- The implementation is suitable for testing the timing/control architecture, not for claiming regulation-perfect VSC behaviour.
- Godot parser/runtime and Android tests remain pending.


## Phase 3 — FIA Belgian GP 2026 VSC source audit and infringement handling

Event reference: 2026 Belgian Grand Prix, 17–19 July 2026.

### Public FIA source facts captured

- FIA Document 7, issued 16 July 2026, identifies 22 FIA light panels (01–22), the marshal-post labels, the corner sequence, and the official lap-sector distances of 2.254 km, 2.820 km and 1.930 km (7.004 km centreline).
- The 22-panel sequence has been recorded as 22 adjacent panel-to-panel marshalling-sector references in `data/circuits/spa_vsc_2026_fia_reference.json`.
- FIA 2026 Sporting Regulations, Section B, Issue 06, Article B5.12.2 (28 April 2026) defines a marshalling sector as the section between adjacent FIA light panels. It requires each car to remain above the FIA ECU minimum time at least once in every marshalling sector, at both Safety Car Lines, and when the light panels turn green.
- The same article gives the stewards discretion to impose a 5-second penalty, 10-second penalty, drive-through penalty or stop-and-go penalty for failure to remain above the minimum time.

### Data that the public documents do not provide

- FIA Document 7 is a circuit drawing. It shows where the light panels and marshal posts are placed visually, but it does not provide numeric latitude/longitude or Godot world-space X/Z coordinates. Therefore the official panel-to-panel sector list is recorded, but numeric positions remain null until digitised and calibrated against the project's own Spa spline. No map artwork is embedded in the project.
- The reviewed public Belgian GP event documents do not provide a numeric per-sector FIA ECU minimum-time table. The regulation says the minimum time is set by the FIA ECU. Practice/qualifying SC2-to-SC1 maximum-time notes are a different control and must not be substituted for the VSC ECU minimum times.
- The existing 32 m/s calculation is therefore retained only as a clearly labelled gameplay fallback. The runtime uses 22 equal-distance test segments, not the real FIA boundary geometry, until the source drawing is digitised and a verified ECU profile is available.

### VSC warnings and penalties added

- Early sector crossings now emit a structured VSC violation event and Race Control warning for the relevant car and test sector.
- Race Manager records 5-second time penalties against the driver and uses penalty-adjusted times for finish classification.
- Current game adjudication policy: first detected infringement warns; a later infringement adds a 5-second time penalty. This is a configurable game-design policy, not a statement that FIA regulations require an automatic escalation.
- Drive-through and stop-and-go options are listed in the FIA rule reference, but are not yet physically executed by the game's pit workflow. They must not be presented as implemented.

### Validation status

- Source code and data files updated on the feature branch.
- The GDScript test file has been expanded for 22-sector simulation fallback, infringement event emission and race time-penalty storage.
- Godot parser/runtime and Android tests have not been run in this environment. No test pass is claimed.


Additional VSC checkpoint boundary:
- FIA Document 7 also labels Safety Car Line 1 and Safety Car Line 2 on the pit-lane drawing. Their numeric project-progress/world coordinates are not published as a data table and remain null in the reference JSON.
- The runtime therefore does not claim to verify the B5.12.2 Safety Car Line 1/2 minimum-time checks or the timing condition at the green-light transition yet. These checkpoints must be digitised and supplied with ECU thresholds before official-mode enforcement.
- The official-profile loader now rejects profiles unless each sector includes explicitly verified map-digitisation status and FIA ECU minimum-time status. Partial/reference-only records cannot be promoted to an official runtime profile.
