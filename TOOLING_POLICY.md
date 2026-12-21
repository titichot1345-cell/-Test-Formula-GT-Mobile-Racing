# Formula GT Mobile Racing — Tooling Policy

Updated: 2026-12-21

## Non-negotiable cost controls
1. Use free tiers and locally available tools only.
2. Do not start a paid trial, enable billing, add credits, purchase a subscription, or invoke a metered paid API.
3. If a task may incur a charge or its free allowance cannot be verified, stop and ask the project owner before proceeding.
4. Check the current plan, quota, machine availability, storage and usage limits before each substantial run, export or deployment.
5. Prefer offline/local processing when practical. Do not start cloud compute merely to test something that can be checked locally.
6. Never enable scheduled jobs or CI workflows until their free-minute/usage allowance and trigger behavior have been checked.

## Approved tool roles
| Tool | Approved role | Guardrails |
|---|---|---|
| Godot 4 | Main game engine, scene editing, local tests and Android export | Free/open-source; validate export templates and device requirements before building |
| GitHub Free | Source control, issues, documentation and version history | No paid Actions minutes, Codespaces, Copilot paid tier or paid add-ons |
| Deepnote Free | F1 data research, Python/SQL notebooks and SQLite preparation | Use only an available free Basic machine; check monthly quota first; do not select unavailable larger machines |
| Blender | Optional local 3D modeling and GLB export | Free/open-source; prefer local Android-compatible workflows where supported |
| Canva Free | Optional presentation and project graphics | Free assets/features only; avoid Pro-only elements |
| Vercel Hobby | Optional personal web demo only | Use only if needed; no Pro upgrade and no commercial deployment under Hobby |

## Tool selection by task
- Game code, physics, scenes, UI and Android builds: Godot 4.
- Version history, source files and change review: GitHub.
- Historical race data, cleaning, SQL and SQLite validation: Python/SQL in Deepnote Basic or local Python.
- 3D assets: Blender or another verified free GLB tool; check export format before adopting.
- Graphics and presentation: Canva Free or local tools.

## Quality and safety gates
- Keep raw source data separate from transformed data; record source URL, retrieval time (UTC), payload hash and verification status.
- Never invent missing race data or label downloaded data as verified without validation.
- Run relevant smoke tests after code changes; record exact command, environment, result and error text.
- Do not claim a game build or Android runtime test passed unless it was actually run on the target engine/device.
- Keep known limitations visible in the README and test log.

## Merge policy (owner update 2026-12-21)
- The owner superseded the previous no-auto-merge instruction. During authorized development work, create a PR against main, run relevant free local validation, confirm the current head and base, and merge automatically when tests pass and no merge conflict or failing required check exists.
- If validation fails or a change could incur charges, do not merge it. Preserve other contributors' commits and do not force-push main.
- This is a development workflow instruction, not a scheduled or continuously running automation. Repository-native auto-merge may require enabling a setting; direct tested PR merges are acceptable. Do not enable billable infrastructure.
