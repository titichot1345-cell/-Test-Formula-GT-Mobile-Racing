# Formula GT web changes

## 2026-12-21 • Garage selection (development)

- WebGL garage now offers the original lightweight car, Mercedes F1 2020 and the external Concept 2026. Only the selected high-detail car is requested. The local preview uses the race model. CPU and 2D retain their existing graphics. Physics is shared and unchanged.
- The picker remembers successful choices, cancels superseded requests and discards stale decodes. Old geometry, materials, textures and image bitmaps are released on replacement.
- [Mercedec F1 2020](https://sketchfab.com/3d-models/mercedec-f1-2020-0d97207d829441ba95952598f84e8d63) by [Kevin Love SketchFab](https://sketchfab.com/Tyler_Kevin), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) per supplied GLB metadata. Source date unknown. Accessed 2026-12-21. Stored unmodified in 17 consecutive binary parts w11-00 to w11-16 (1,000,000 bytes except last). Vite emits cars/w11.glb. Scaled to 5.25 scene units and rotated at runtime. Verify asset and livery rights before public release.
- [Three.js GLTFLoader documentation](https://threejs.org/docs/pages/GLTFLoader.html), undated, accessed 2026-12-21. Loader and ImageBitmap cleanup guidance.
- Node 24 tests passed for garage, drive (15 checks) and CPU (14 checks). Blender 4.3.2 imported 43 meshes and 48 images. The isolated build hook produced byte-identical GLB data.
- Pending full Vite build, nested Pages WebGL test, mobile profiling, wheel rig and livery review. Do not promote before visual and device QA.

## 2026-12-21 • GitHub Pages garage

- Build with `PAGES_PARTS=1 npm run build` to reuse all 17 existing Mercedes blobs on Pages. The default build still emits a single GLB.
- Limit split downloads to three concurrent requests and assemble by offset. Regression checks compare the reconstructed model byte for byte with delayed responses.
- Reference: [MDN Promise.all](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Promise/all), accessed 2026-12-21.
- Next: measure GPU memory and load time on physical Android phones.

## 2026-12-21 • Mobile garage download recovery

- Report completed bytes of the split W11 model and distinguish decoding from downloading. Abort outstanding transfers on first failure, cancellation or 30 seconds without a completed part. Keep the previous vehicle usable after failure.
- In a simulated first-part failure with delayed siblings the previous loader issued 17 requests, the new loader issued 3. This is a request count, not a device speed benchmark.
- Node garage tests and PAGES_PARTS=1 npm run build passed. Chromium 143 with software WebGL2 at 640×320 recovered from simulated HTTP 503 and accelerated the lightweight car. Physical Android performance and successful HD driving still need validation.
- Reference [MDN AbortController.abort](https://developer.mozilla.org/en-US/docs/Web/API/AbortController/abort), accessed 2026-12-21.

## 2026-12-21 • World circuit prototypes

- 24 selectable venues including the existing Spa. Preview uses estimated layouts, separate best-lap keys, wrapped guides for non-multiple-of-four lengths and a raised Suzuka crossing. Madrid remains provisional.
- Source URLs, provenance, versions, reference widths and limits are in world/data/dossiers.json. Map data attribution is in the HTML and world/data/LICENSE.md.
- Node tests passed for 24 cyclic guides, 15 driving checks and 14 CPU/terrain checks. Chromium 143 simulated touch at 812×375 passed Madrid CPU and Suzuka WebGL2 launch/acceleration. PAGES_PARTS=1 build passed with a JS chunk size warning. No physical device benchmark.
- Separate Godot and Blender project under world/. Smoke test loaded 24 generated GLBs and passed 288 surface queries. Prioritize surveyed control validation and pit alignment next.
