const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const dist = path.join(__dirname, 'dist');
const html = fs.readFileSync(path.join(dist, 'index.html'), 'utf8');
const classic = source => source.match(/<script>([\s\S]*?)<\/script>/)?.[1];
assert.equal(classic(html), classic(fs.readFileSync(path.join(__dirname, 'index.html'), 'utf8')),
  'Vite must not inject module tags into classic game code');
assert(!html.includes('cdn.jsdelivr.net'), 'Three must resolve locally');
assert(html.includes('function frame(now)'), 'classic game loop missing');
const scripts = [...html.matchAll(/<script\b[^>]*\bsrc="([^"]+)"/g)];
assert(scripts.length > 0, 'missing compiled entry');
for (const [, src] of scripts) {
  assert(src.startsWith('./assets/'), 'entry must work on a nested Pages path');
  assert(fs.statSync(path.join(dist, src)).size > 0);
}
assert.deepEqual(fs.readFileSync(path.join(dist, 'spa-engine.wav')),
  fs.readFileSync(path.join(__dirname, 'spa-engine.wav')));
const files = fs.readdirSync(path.join(dist, 'assets'));
for (const chunk of ['cpu3d', 'spa3d', 'GLTFLoader']) {
  assert(files.some(name => name.startsWith(chunk + '-') && name.endsWith('.js')),
    'missing lazy chunk ' + chunk);
}
console.log('PASS nested Pages entry, classic loop, lazy renderers and engine audio');
