// Exercise the release shell and loader without a GPU. Run from repository root.
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { Script, runInNewContext } from 'node:vm';
const read = name => readFileSync('build/web/' + name);
const html = read('index.html').toString();
assert(html.includes("const GODOT_THREADS_ENABLED = false"));
assert(html.includes('mountSpa(engine,'));
for (const match of html.matchAll(/<script>([\s\S]*?)<\/script>/g)) new Script(match[1]);
const engine = read('index.js').toString();
new Script(engine);
const loader = engine.slice(engine.indexOf('async function requestAsset'), engine.indexOf('return requestAsset(file)'));
const sandbox = { window: {DecompressionStream}, fetch: async path=>new Response(read(path)), Blob, Response, DecompressionStream, crypto, AbortSignal };
const fetchEngine = runInNewContext(loader+';requestAsset',sandbox);
const result = await fetchEngine('index.wasm');
const wasm = await result.arrayBuffer();
assert.equal(wasm.byteLength,32012415);
assert(WebAssembly.validate(wasm));
const mount = runInNewContext(read('spa_loader.js').toString()+';mountSpa',sandbox);
let mounted = false, total = 0;
await mount({preloadFile: async (bytes,path)=>{
    assert.equal(path,'/tmp/spa_2022.glb');
    assert.equal(bytes.byteLength,161370096);
    mounted=true;
}}, n=>{ assert(n>total); total=n; });
assert(mounted && total===161370096);
sandbox.fetch=async path=>new Response(path==='spa/part-000.bin'?new Uint8Array(1):read(path));
await assert.rejects(mount({},()=>{}),/part-000.bin size/);
console.log('Single-thread WASM validated, original GLB mounted by loader stub, truncated part rejected');
