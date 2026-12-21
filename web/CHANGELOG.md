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
