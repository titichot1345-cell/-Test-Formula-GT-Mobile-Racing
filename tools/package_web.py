"""Prepare a Godot 4.8 single-thread export for the /godot/ Pages subpath."""
import gzip
from pathlib import Path
import sys

root = Path(sys.argv[1])
wasm = root / "index.wasm"
js = root / "index.js"
html = root / "index.html"
source = js.read_text()
shell = html.read_text()
marker = "return fetch(file).then(function (response) {"
if source.count(marker) != 1 or "const GODOT_THREADS_ENABLED = false;" not in shell:
    raise SystemExit("Unexpected engine loader or threaded export")
if (root / "index.pck").stat().st_size > 2_000_000:
    raise SystemExit("Unexpected duplicate assets in game pack")
data = wasm.read_bytes()
if data[:4] != b"\0asm":
    raise SystemExit("Invalid WebAssembly header")
packed = gzip.compress(data, compresslevel=6, mtime=0)
parts = [packed[i:i+5_000_000] for i in range(0, len(packed), 5_000_000)]
for i, part in enumerate(parts):
    (root / f"engine-{i}.bin").write_bytes(part)
# Pages serves binary chunks as opaque bytes. Feed a typed response to the
# stock Godot progress and streaming compilation path, scoped to WASM only.
loader = """async function requestAsset(path) {
    if (!path.endsWith('.wasm')) return fetch(path);
    if (!window.DecompressionStream) throw new Error('Please update your browser to play Formula GT.');
    const chunks = await Promise.all(Array.from({length: COUNT}, async (_, i) => {
        const response = await fetch('engine-' + i + '.bin');
        if (!response.ok) throw new Error('Engine download failed: ' + response.status);
        return response.blob();
    }));
    const stream = new Blob(chunks).stream().pipeThrough(new DecompressionStream('gzip'));
    return new Response(stream, {headers: {'Content-Type':'application/wasm', 'Content-Length':'SIZE'}});
}
return requestAsset(file).then(function (response) {""".replace("COUNT", str(len(parts))).replace("SIZE", str(len(data)))
js.write_text(source.replace(marker, loader))
shell = shell.replace('Formula Racing Mobile', 'Formula GT · Spa | Godot')
shell = shell.replace('<img id="status-splash"', '<strong style="font:italic 900 6vw system-ui;color:#caff44">FORMULA GT</strong><span style="font:600 14px system-ui;letter-spacing:3px">SPA 2022 / GODOT</span><img hidden id="status-splash"')
shell = shell.replace('#status-splash {\n\tmax-height', '#status-splash {\n\tdisplay:none;\n\tmax-height')
shell = shell.replace('<progress id="status-progress"', '''<a href="credits.html" target="_blank" rel="noopener" style="color:#c5d7e3;font:14px system-ui;margin-top:24px">Credits · Spa / Godot</a>
<a href="../" style="color:white;font:14px system-ui;margin-top:14px">กลับไปเกมเวอร์ชันเดิม</a>
<progress id="status-progress"''')
shell = shell.replace('</head>', '''<style>
#status{background:radial-gradient(ellipse at 50% 110%,#1d3b4b,#08131f 74%)}
#status-progress{accent-color:#caff44}
@media (orientation:portrait){body::after{content:'หมุนโทรศัพท์เป็นแนวนอนเพื่อเล่น';pointer-events:none;position:fixed;bottom:12%;left:0;right:0;text-align:center;font:16px system-ui;color:#caff44}}
</style></head>''')
(root / "spa_loader.js").write_bytes(Path("tools/spa_loader.js").read_bytes())
shell = shell.replace('<script src="index.js">','<script src="spa_loader.js"></script><script src="index.js">')
shell = shell.replace('<progress id="status-progress"', '<p id="stage" role="status" style="font:16px system-ui">Spa 2022 · 161 MB</p><progress id="status-progress"')
shell = shell.replace('engine.startGame({', """const stage = document.getElementById('stage');
        window.spaLoadFailed = () => {
            const msg = document.createElement('div');
            msg.style.cssText = 'position:fixed;inset:0;display:grid;place-items:center;background:#101b29;color:white;font:18px system-ui';
            msg.innerHTML = '<a style="color:white" href="../">โหลด Spa ไม่สำเร็จ · กลับเกมเดิม</a>';
            document.body.appendChild(msg);
        };
        mountSpa(engine, (done, bytes) => {
            statusProgress.max = bytes;
            statusProgress.value = done;
            stage.textContent = 'Spa 2022 · ' + (done/1e6).toFixed(1) + ' / 161.4 MB';
        }).then(() => {
            stage.textContent = 'กำลังเปิดสนามเต็มรูปแบบ · Loading 3D scene';
            return engine.startGame({""").replace('}).then(() => {\n\t\t\tsetStatusMode', '}); }).then(() => {\n\t\t\tsetStatusMode')
html.write_text(shell)
(root / "credits.html").write_text("""<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Formula GT · Credits</title><style>body{font:18px/1.6 system-ui;max-width:44em;margin:6vh auto;padding:1em;background:#08131f;color:white}a{color:#caff44}</style>
<a href="./">← Formula GT</a><h1>Spa 2022</h1>
<p>Route and elevation adapted from <a href="https://sketchfab.com/3d-models/circuit-de-spa-francorchamps-2022-layout-ac681fbf548144498c130c3aa0adeb54">Circuit de Spa-Francorchamps 2022 layout</a> by Dave Love SketchFab, <a href="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</a>. Complete original GLB, adapted driving path and estimated pit route and timing. Original vehicle shapes and estimated simulation parameters.</p>
<p>Built with <a href="https://godotengine.org/license/">Godot Engine 4.8 • MIT license</a>. <a href="https://github.com/godotengine/godot/blob/4.8-stable/COPYRIGHT.txt">Third-party notices</a>.</p>
<pre style="white-space:pre-wrap">""" + Path("LICENSE").read_text() + "</pre>")
if gzip.decompress(b''.join((root/f"engine-{i}.bin").read_bytes() for i in range(len(parts)))) != data:
    raise SystemExit("WASM verification failed")
wasm.unlink()
print(f"Verified {len(parts)} parts, {len(packed)} compressed bytes, {len(data)} decoded bytes")
