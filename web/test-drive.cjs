#!/usr/bin/env node
// Lightweight regression checks for the standalone Canvas prototype.
// Run from the game directory: node web/test-drive.cjs
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const htmlPath = path.join(__dirname, 'index.html');
const html = fs.readFileSync(htmlPath, 'utf8');
const script = html.match(/<script>([\s\S]*?)<\/script>/i)?.[1];
assert.ok(script, `No inline game script found in ${htmlPath}`);

function makeElement(extra = {}) {
  return Object.assign({
    hidden: false, value: 0, selectedIndex: 0, textContent: '',
    classList: { add() {}, remove() {} },
    setPointerCapture() {},
  }, extra);
}

const noop = () => {};
const gradient = { addColorStop: noop };
const canvasContext = new Proxy({
  createLinearGradient: () => gradient,
  beginPath: noop, closePath: noop, fill: noop, fillRect: noop,
  arc: noop, save: noop, restore: noop, translate: noop, scale: noop,
  rotate: noop, lineTo: noop, stroke: noop, fillText: noop,
}, { set(target, key, value) { target[key] = value; return true; } });

function createGame() {
  const buttons = ['ArrowLeft', 'ArrowRight', 'ArrowDown', 'ArrowUp']
    .map(key => makeElement({ dataset: { k: key } }));
  const c = makeElement({ width: 320, height: 640, getContext: () => canvasContext });
  const main = makeElement(), nav = makeElement({ children: buttons });
  const pause = makeElement(), go = makeElement(), reset = makeElement();
  const mode = makeElement({ selectedIndex: 0 });
  const s = makeElement({ value: 55 }), a = makeElement({ value: 65 });
  const vol = makeElement({ value: 0 });
  const elements = { c, m: main, n: nav, pause, go, reset, mode, s, a, vol };
  const context = vm.createContext({
    ...elements,
    innerWidth: 320, innerHeight: 640,
    screen: { orientation: { angle: 0 } },
    document: { querySelectorAll: () => [] },
    navigator: { getGamepads: () => [] },
    window: {},
    requestAnimationFrame: noop,
    Math, Date, console,
  });
  vm.runInContext(`${script}\n;globalThis.__test = {
    start() { run = true; },
    stop() { run = false; },
    key(name, down) { K[name] = down ? 1 : 0; },
    step(now) { frame(now); },
    state() { return { v, d, x, time, lap, splits: [...splits], previous: [...previous], best, S1, S2, L, trap, trapSpeed, slip }; },
    set(values) { if ('v' in values) v = values.v; if ('d' in values) d = values.d; if ('x' in values) x = values.x; if ('time' in values) time = values.time; if ('splits' in values) splits = [...values.splits]; if ('previous' in values) previous = [...values.previous]; },
  };`, context, { filename: 'web/index.html' });
  return context.__test;
}

function advance(game, count, stepMs = 50, from = 0) {
  for (let i = 1; i <= count; i++) game.step(from + i * stepMs);
}

function test(name, fn) {
  try { fn(); console.log(`PASS ${name}`); }
  catch (error) { console.error(`FAIL ${name}\n${error.stack}`); process.exitCode = 1; }
}

test('stationary steering does not move the car sideways', () => {
  const game = createGame(); game.start(); game.key('ArrowRight', true);
  advance(game, 120);
  const state = game.state();
  assert.equal(state.v, 0, 'car should remain stopped without throttle');
  assert.ok(Math.abs(state.x) < 0.01, `lateral offset drifted while stopped: ${state.x}`);
});

test('throttle accelerates and brake reduces speed to zero', () => {
  const game = createGame(); game.start(); game.key('ArrowUp', true);
  advance(game, 60);
  const accelerated = game.state().v;
  assert.ok(accelerated > 0.5, `throttle failed to accelerate: ${accelerated}`);
  game.key('ArrowUp', false); game.key('ArrowDown', true);
  advance(game, 60, 50, 3000);
  const stopped = game.state().v;
  assert.equal(stopped, 0, `brake should stop the car, got ${stopped}`);
});

test('off-track car can recover and accelerate back toward the track', () => {
  for (const offset of [8.5, -8.5]) {
    const game = createGame(); game.start();
    game.set({ x: offset, v: 0 }); game.key('ArrowUp', true);
    advance(game, 20);
    let state = game.state();
    assert.ok(state.v > 0, `off-track throttle failed to launch from ${offset}: ${state.v}`);

    game.key(offset > 0 ? 'ArrowLeft' : 'ArrowRight', true);
    let recovered = false;
    for (let i = 21; i <= 420; i++) {
      game.step(i * 50);
      state = game.state();
      if (Math.abs(state.x) <= 6) { recovered = true; break; }
    }
    assert.ok(recovered, `inward steering did not recover from ${offset}; final offset=${state.x}, speed=${state.v}`);
  }
});

test('sector timestamps and completed lap sectors remain finite and consistent', () => {
  const game = createGame(); game.start();
  let state = game.state();
  game.set({ v: 70, d: state.trap - 2, time: 90 });
  game.step(50); game.step(100);
  state = game.state();
  assert.ok(state.trapSpeed > 0, `speed trap was not recorded: ${state.trapSpeed}`);

  game.set({ v: 70, d: state.S1 - 2, time: 100 });
  game.step(150); game.step(200);
  state = game.state();
  assert.equal(state.splits.length, 1, 'S1 should be recorded exactly once');
  assert.ok(Number.isFinite(state.splits[0]) && state.splits[0] > 0, `invalid S1: ${state.splits[0]}`);

  game.set({ v: 70, d: state.S2 - 2 });
  game.step(250); game.step(300);
  state = game.state();
  assert.equal(state.splits.length, 2, 'S2 should be recorded exactly once');
  assert.ok(Number.isFinite(state.splits[1]) && state.splits[1] > 0, `invalid S2: ${state.splits[1]}`);

  game.set({ v: 70, d: state.L - 2 });
  game.step(350); game.step(400);
  state = game.state();
  assert.equal(state.lap, 2, 'finish line should advance the lap');
  assert.equal(state.previous.length, 3, 'finished lap should retain three sectors');
  assert.ok(state.previous.every(value => Number.isFinite(value) && value > 0), `invalid sectors: ${state.previous}`);
  const lapTime = state.previous.reduce((sum, value) => sum + value, 0);
  assert.ok(Math.abs(lapTime - state.best) < 0.0001, `sector sum ${lapTime} does not match lap ${state.best}`);
});
