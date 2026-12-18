# Agent Team — Formula GT Mobile Racing

This document is the shared operating contract for every AI agent and human contributor working on this repository.

## 1. Team roles and initial ownership

Ownership identifies the default lead for a subsystem. It is not a prohibition against fixing a defect outside that area; the cross-file repair rule below takes precedence when a safe fix requires it.

| Agent | Role | Default ownership |
|---|---|---|
| 01 | Technical Lead / Architect | Project architecture, shared interfaces, integration, `docs/`, and changes to `scripts/main.gd` |
| 02 | Vehicle Physics Engineer | Vehicle dynamics, chassis, suspension, steering, tyres-to-vehicle integration, powertrain and aero simulation |
| 03 | 3D Technical Artist | Vehicle, circuit, environment, cockpit, wheel, material, collision and LOD assets |
| 04 | Racing Systems Engineer | AI opponents, race state, timing, standings, strategy, pit systems and race control |
| 05 | UI / Mobile Engineer | HUD, dashboard, touch controls, controller input, menus, camera presentation and Android-specific UX |
| 06 | QA / Performance Auditor | Regression tests, static analysis, test evidence, visual checks, performance measurements and QA log |

Suggested default code areas:

- Agent 01: `docs/`, integration interfaces, and the central scene / entry-point files.
- Agent 02: `systems/vehicle/`, `systems/physics/`, and explicitly assigned vehicle-related files.
- Agent 03: `assets/vehicles/`, `assets/tracks/`, `assets/environment/`, and asset import metadata.
- Agent 04: `ai/`, `systems/race_management/`, `systems/race_control/`, `systems/timing/`, and `systems/pit_system/`.
- Agent 05: `systems/dashboard/`, `systems/input/`, and assigned presentation files.
- Agent 06: `tests/`, `QA_LOG.md`, and review comments. QA may prepare a corrective patch when authorized by the task and must identify every changed path.

These directories describe intended ownership, not a claim that every directory already exists. Confirm the repository tree before adding or moving files.

## 2. Cross-file defect repair and disclosure

1. An agent should normally work within its assigned area.
2. If a defect cannot be fixed safely within that area, the agent may modify the additional file or subsystem that is necessary to resolve it. Do not leave a known integration defect unfixed solely because the file belongs to another role.
3. Before changing an out-of-area file, inspect its callers, dependencies, and relevant tests. Coordinate with the owning agent or Technical Lead when possible; avoid simultaneous edits to the same file.
4. In the pull request, explicitly report:
   - each file changed outside the agent's default ownership;
   - the defect or dependency that required the change;
   - the reason the chosen change is the smallest safe repair;
   - affected interfaces or dependent systems; and
   - tests run and their exact results.
5. Do not silently expand the task into unrelated refactoring. Keep necessary cross-file repairs narrow and reviewable.

## 3. Branch and pull-request workflow

- Every independent task must use its own Git branch and pull request. Never develop directly on `main`.
- Use descriptive branch names, for example `fix/weather-single-update`, `feat/vehicle-suspension`, `asset/car-chassis-glb`, or `test/race-control-regression`.
- Keep a branch focused on one coherent change. Split unrelated work into separate branches and pull requests.
- A pull request must explain purpose, implementation, changed files, cross-ownership changes, known limitations, and test evidence.
- Request review from the relevant subsystem owner and Agent 01. Agent 06 should review test coverage and regressions.
- Resolve review comments and required checks before merge. Do not self-report a pull request as merged unless GitHub confirms it.

## 4. Testing and completion criteria

A task is not complete merely because code was written or committed.

- Identify the relevant tests before implementation.
- Add or update regression tests for corrected behavior.
- Run the relevant test commands and record the Godot version, exact command, exit code, and essential output.
- For changes spanning systems, run all affected smoke tests and a project parse/import check.
- Test game behavior in the Godot runtime when the change affects scenes, rendering, physics, controls, timing, AI, or gameplay.
- Test Android behavior on a target device for touch, sensors, controller mappings, orientation, permissions, frame pacing, memory, and thermal/performance concerns as relevant.
- If a required environment or device is unavailable, mark the test **NOT RUN / BLOCKED**, state why, and do not claim PASS.
- Static code inspection, JSON validation, or a successful unit test does not prove GPU rendering, real-device behavior, physical accuracy, or full gameplay correctness.

Existing smoke-test commands:

```sh
godot --headless --editor --path . --quit
godot --headless --path . --script res://tests/tyre_system_smoke_test.gd
godot --headless --path . --script res://tests/race_manager_smoke_test.gd
godot --headless --path . --script res://tests/touch_control_smoke_test.gd
```

Run commands from the project root with Godot 4 installed. Do not report a command as passed unless it was actually executed and its exit status was checked.

## 5. Physics, FIA and tyre-data integrity

- Never invent vehicle-physics values, FIA regulations, official event procedures, Pirelli tyre properties, telemetry, circuit measurements, minimum times, or penalties and present them as authentic.
- Distinguish clearly between measured data, official published data, derived calculations, assumptions, and gameplay approximations.
- For official claims, record the source URL or document title, season/event applicability, publication or retrieval date, units, and relevant section/page when available.
- If authoritative evidence is unavailable, label the value as an estimate or placeholder and explain its limitations.
- Do not claim the project is a validated F1 or FIA-compliant vehicle simulation unless that validation has actually been performed.

## 6. 3D asset requirements

Every 3D asset admitted to the project must include or document:

- License and provenance, including source or generator and permission to use.
- Stable asset name, version, and source-file identity or hash where practical.
- Coordinate system, units, forward/up axes, origin, and meaningful pivot placement.
- Collision representation appropriate to gameplay; use simple collision proxies where detailed render meshes are unsuitable.
- Mobile performance budget: polygon/vertex count, material count, texture dimensions/formats, draw-call considerations, and LOD strategy when needed.
- Export format and import settings compatible with the selected Godot 4 version. Use GLB/glTF when appropriate.
- Validation of transforms, scale, normals, material references, texture packaging, and actual engine import.

A file extension or successful export alone does not prove that an asset is game-ready. Keep source assets separate from optimized runtime outputs.

## 7. Copyright and licensing

- Do not add logos, liveries, team branding, driver likenesses, proprietary vehicle models, track scans, textures, sounds, or other copyrighted assets without an appropriate license or permission.
- Prefer original designs and clearly licensed assets. Preserve license notices and attribution requirements.
- Do not copy source code, assets, or distinctive screen designs from another game.
- When a license is unclear or incompatible, do not admit the asset until the issue is resolved.

## 8. Free-tool and cost policy

- Use free and locally available tools by default, including Godot 4, Blender, Git, and GitHub features within the available free allowance.
- Do not start a paid trial, enable billing, purchase credits, subscribe, or invoke a metered paid API or paid asset-generation service automatically.
- Before any action that may incur cost or consume a limited quota, stop and disclose the service, action, possible cost/quota impact, and free alternative. Proceed only after the project owner explicitly approves that specific paid action.
- Prefer local/offline validation where practical. Verify free-tier and quota constraints before relying on hosted compute, CI minutes, storage, or external generation.
- Never request or place account passwords, API keys, access tokens, or other secrets in prompts, source files, issues, logs, or pull requests.

## 9. Required pull-request report

Every implementation pull request must include:

1. **Goal:** what behavior or defect is addressed.
2. **Changes:** paths changed and a brief explanation.
3. **Cross-ownership changes:** exact paths, reason, dependencies, and owning-agent coordination.
4. **Tests:** exact commands, environment/version, exit codes, and results.
5. **Runtime evidence:** Godot / Android / rendering checks performed, or explicit NOT RUN / BLOCKED status.
6. **Data and asset provenance:** sources, assumptions, licenses, and validation where relevant.
7. **Limitations:** what remains approximate, incomplete, or unverified.
8. **Cost declaration:** confirm no paid services or metered APIs were used, or disclose the specifically approved exception.

## 10. Definition of done

A change is ready for review only when it is focused, documented, tested to the extent possible, and submitted as a pull request from its own branch. It is ready to merge only after review, required checks, and all material test blockers or known limitations have been addressed or explicitly accepted by the project owner.
