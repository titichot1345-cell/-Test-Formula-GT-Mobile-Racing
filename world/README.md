# Formula GT | World Circuit Lab • 2026-12-21

**Experimental layouts.** This is a 24-venue scope, not a claim about which events took place or about the accuracy of a virtual model. Start with Godot 4.8.stable.official.6b1d9928d. In the assembled archive, extract all files, import world/project.godot and press F5. Do not open the parent game's project. Choose a circuit in the upper left. Use arrow keys or on-screen pedals and steering buttons. P arms an assisted pit pass at the next entrance. The current road-relative controller assists forward progress. PIT is a prototype path and speed cap, without crew, penalties or tyre service.

## Reproduction from the Git sources
Run from the repository root using Python with NumPy, SciPy and Shapely 2. Tested versions 2.3.5, 1.17.0 and 2.2.0 respectively (check your local installation). Use Blender 4.3.2. Models and Blender files are build products included in the assembled archive. Rebuilds overwrite generated outputs, so keep custom modeling in a separate copy.

```sh
python world/tools/build.py
blender -b --factory-startup --python-exit-code 1 -P world/tools/blender_tracks.py --
godot --headless --path world --script res://smoke.gd
godot --path world
```

Pass optional space-separated codes after -- to export only those venues. The headless test requires all 24. Validate the final COMPLETE line and reject script errors. Build scripts write generated geometry only. The separate optional web command `python world/tools/catalog.py` rewrites the marked track list in web/index.html. Run `PAGES_PARTS=1 npm run build` in web with the locked dependencies installed. For the browser tests set CHROMIUM to a compatible executable, then run `node test-world.cjs` and `node test-world-browser.mjs`.

## Origins and model contract
The circuit dossiers and individual data files are keyed by the same three-letter codes. See data/dossiers.json and data/LICENSE.md. Tomislav Bacinger's MIT GeoJSON supplied the sampled controls. Official F1 event lengths or FIA Grade 1 GP lengths constrain the projected path scale, not the accuracy of its shape. Monaco and Las Vegas differ by metres between documents. Madrid's licensed distance is 5,414 m while GIS metadata says 5,474. Madrid is explicitly provisional. Do not use the reference widths as surveys. Unknowns stay unknown. Bahrain and Jeddah use FIA GP variants independently of event status.

The editable longitude/latitude arrays feed a local equirectangular projection, periodic smoothing and cubic interpolation. Arc steps are about 4 m, with wrap from the last sample to zero. Blender uses east/north/up in metres. Godot and GLB use east/up/south. Each JSON sample holds [east, south, height, halfWidth, crossSlope, signedCurvaturePerMetre, pitOffset, guideOffset]. The tangent is the normalized difference of adjacent positions. Start is the first control. Local radii are derived estimates from reciprocal absolute curvature, undefined on straight segments. The cyclic Blender Bezier is a decimated editing guide. Regenerate mesh strips from the numerical controls after edits.

The width envelope adds up to 0.30 m per side to half the reference width or a 12 m default, capped at tight bends. Signed cross-slope is limited to 3.5%. Height is neutral except a 9 m smooth synthetic overpass at Suzuka. Kerb pieces follow local curvature on the inside of corners. Pit location minimizes curvature and conflict with other centerline samples near the seam. A 72-step pit route merges at both ends. Garage and box positions are approximate. Twelve checkpoints and equal-distance sectors are simulation conventions. The controller caps pit speed at 16.66 m/s, a gameplay value only. Mesh collisions are static and separately queryable. The driving model currently constrains lateral movement numerically, without full wheel/contact physics. Guide offsets are a heuristic, not validated AI.

## Known gaps
No survey, homologation of virtual geometry, verified kerb maps, precise pit rules, service roads, marshal or medical infrastructure survey, custom landmark set, full collision sweep, advanced LOD policy, real track texture or scanned elevation. Scenery is procedural, themed and repeated. Tunnel placement is illustrative. The web preview uses existing driving, timing and car systems with a simplified independently smoothed layout, legacy Spa and relative elevation at Suzuka. It does not import these GLBs or simulate these pit routes. PB storage is separated by venue. Godot, desktop Chromium emulation and physical mobile tests are separate gates.
