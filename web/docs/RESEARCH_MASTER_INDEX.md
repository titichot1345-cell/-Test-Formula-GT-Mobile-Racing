# Phase 01 source ledger

Accessed 2026-12-21 Thailand. Five distinct developer documents verified across five domains (level 2). Publication dates unknown. G1 excluded. IDs use the research category prefix. Domain is in each URL.

| ID | Site / owner | URL | Finding | Application and limit |
|---|---|---|---|---|
| O1 | Vite | https://vite.dev/guide/build.html | Relative base resolves built assets under a subdirectory | Check built URLs, not a live Pages deployment |
| H1 | Three.js | https://threejs.org/docs/pages/WebGLRenderer.html | WebGLRenderer requires WebGL2 | Check CPU fallback, no GPU performance guarantee |
| I1 | Dimforge / Rapier | https://rapier.rs/docs/user_guides/javascript/rigid_bodies/ | Dynamic body builder supports gravity-driven simulation | Collision smoke only, no tyre data |
| G1 | Blender Foundation | https://docs.blender.org/manual/en/latest/addons/import_export/scene_gltf2.html | UNVERIFIED – inaccessible | Excluded |
| O2 | Playwright / Microsoft | https://playwright.dev/docs/network | Page routing intercepts browser requests | Only intercepted traffic tested |
| O3 | TypeScript / Microsoft | https://www.typescriptlang.org/tsconfig/strict.html | strict enables a group of type checks | TS only, not classic JS |

[Audit](RESEARCH_SOURCE_AUDIT.md) · [Findings](RESEARCH_FINDINGS.md) · [Parameters](RESEARCH_TECHNICAL_DATABASE.md) · [Gaps](RESEARCH_GAPS.md)
