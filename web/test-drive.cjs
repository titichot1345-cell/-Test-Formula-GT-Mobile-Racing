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
    checked: false, type: '', style: {},
    classList: { add() {}, remove() {} },
    setPointerCapture() { this.captured = true; },
    releasePointerCapture() { this.captured = false; },
    hasPointerCapture() { return !!this.captured; },
    getBoundingClientRect() { return this.rect || { left: 0, top: 0, width: 100, height: 100, right: 100, bottom: 100 }; },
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

function createGame(gamepads = [], storage = new Map(), storageBlocked = false) {
  const buttons = ['ArrowLeft', 'ArrowRight', 'ArrowDown', 'ArrowUp']
    .map(key => makeElement({ dataset: { k: key } }));
  const c = makeElement({ width: 320, height: 640, getContext: () => canvasContext });
  const main = makeElement(), nav = makeElement({ children: buttons });
  const pause = makeElement(), go = makeElement(), reset = makeElement();
  const mode = makeElement({ selectedIndex: 0 });
  const s = makeElement({ value: 55 }), a = makeElement({ value: 65 });
  const vol = makeElement({ value: 0 });
  const wheel = makeElement(), manual = makeElement(), power = makeElement({ value: 100 });
  const tc = makeElement({ value: 40 }), stopping = makeElement({ value: 100 });
  const up = makeElement(), down = makeElement(), camera = makeElement();
  const shifts = makeElement(), autoGas = makeElement(), autoBrake = makeElement();
  const slide = makeElement(), quality = makeElement();
  const elements = { c, m: main, n: nav, pause, go, reset, mode, s, a, vol,
    wheel, manual, power, tc, stopping, up, down, camera, shifts, autoGas, autoBrake, slide, quality };
  const lookup = id => elements[id] || null;
  const context = vm.createContext({
    ...elements,
    innerWidth: 320, innerHeight: 640,
    screen: { orientation: { angle: 0 } },
    document: { querySelectorAll: () => [], getElementById: lookup },
    navigator: { getGamepads: () => gamepads },
    localStorage: {
      getItem: key => storage.get(key) ?? null,
      setItem: (key, value) => { if (storageBlocked) throw new Error('storage blocked'); storage.set(key, value); },
    },
    window: { addEventListener: noop },
    requestAnimationFrame: noop,
    Math, Date, console,
  });
  vm.runInContext(`${script}\n;globalThis.__test = {
    elements: { wheel, manual, power, tc, stopping, up, down, mode, n, slide, autoGas, autoBrake },
    start() { run = true; },
    stop() { run = false; },
    key(name, down) { K[name] = down ? 1 : 0; },
    keyEvent(name, down, repeat = false) { (down ? onkeydown : onkeyup)({ key: name, repeat }); },
    step(now) { frame(now); },
    state() { return { impact, v, d, x, time, lap, turn, hand, tilt, gyroInput, selectedGear, rpm:engine.rpm, splits: [...splits], previous: [...previous], best, S1, S2, L, trap, trapSpeed, slip, keys: { ...K }, pointer: typeof pointerInputs === 'undefined' ? {} : { ...pointerInputs } }; },
    orientation(beta, gamma) { ondeviceorientation({ beta, gamma }); },
    screenAngle(value) { screen.orientation.angle = value; },
    set(values) { if ('slip' in values) slip=values.slip; if ('v' in values) v = values.v; if ('d' in values) d = values.d; if ('x' in values) x = values.x; if ('time' in values) time = values.time; if ('splits' in values) splits = [...values.splits]; if ('previous' in values) previous = [...values.previous]; },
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

test('touch wheel, manual shifts and wheel capture release work', () => {
  const game = createGame();
  const { wheel, manual, mode, up, down } = game.elements;
  game.start(); mode.selectedIndex = 3; manual.checked = true;
  up.onclick();
  assert.equal(game.state().selectedGear, 2, 'manual up control should select second gear');
  down.onclick();
  assert.equal(game.state().selectedGear, 1, 'manual down control should select first gear');
  game.keyEvent('e', true);
  assert.equal(game.state().selectedGear, 2, 'E should shift up in manual mode');
  game.keyEvent('q', true);
  assert.equal(game.state().selectedGear, 1, 'Q should shift down in manual mode');

  wheel.onpointerdown({ pointerId: 7, clientX: 90 });
  assert.ok(game.state().hand > 0.7, `wheel did not steer right: ${game.state().hand}`);
  wheel.rect = { left: 100, top: 0, width: 200, height: 100, right: 300, bottom: 100 };
  wheel.onpointermove({ pointerId: 7, clientX: 100 });
  assert.ok(game.state().hand > 0, `wheel move used a changed bounding rect: ${game.state().hand}`);
  wheel.onlostpointercapture({ pointerId: 7 });
  assert.equal(game.state().hand, 0, 'wheel release should clear held steering');
});

test('touch pedal release clears input and drag pressure stays analog', () => {
  const game = createGame();
  const { n, slide } = game.elements;
  game.start(); slide.checked = true;
  const throttle = n.children[3];
  throttle.onpointerdown({ pointerId: 4, clientY: 25 });
  let state = game.state();
  const held = state.pointer.ArrowUp;
  assert.ok(held > 0.5 && held < 1, `drag throttle should report partial pressure, got ${held}`);
  throttle.onpointercancel({ pointerId: 4 });
  state = game.state();
  assert.equal(state.pointer.ArrowUp ?? state.keys.ArrowUp ?? 0, 0, 'touch cancel should release throttle');
});

test('keyboard and touch holds stay independent when either is released', () => {
  const game = createGame();
  const throttle = game.elements.n.children[3];
  game.start();
  game.keyEvent('ArrowUp', true);
  throttle.onpointerdown({ pointerId: 9, clientY: 10 });
  throttle.onpointerup({ pointerId: 9 });
  assert.equal(game.state().keys.ArrowUp, 1, 'releasing touch must preserve the keyboard hold');
  throttle.onpointerdown({ pointerId: 10, clientY: 10 });
  game.keyEvent('ArrowUp', false);
  assert.equal(game.state().pointer.ArrowUp, 1, 'releasing keyboard must preserve the touch hold');
  throttle.onpointercancel({ pointerId: 10 });
  assert.equal(game.state().pointer.ArrowUp, 0, 'touch cancellation must clear its own hold');
});

test('gamepad analog steering and trigger throttle are read in gamepad mode', () => {
  const buttons = Array.from({ length: 8 }, () => ({ value: 0, pressed: false }));
  buttons[7] = { value: 0.8, pressed: true };
  const pad = { axes: [-0.9], buttons };
  const game = createGame([null, pad]);
  game.start(); game.elements.mode.selectedIndex = 1;
  game.step(50);
  const state = game.state();
  assert.ok(state.v > 0, `gamepad trigger did not accelerate: ${state.v}`);
  assert.ok(state.turn < 0, `gamepad axis did not steer left: ${state.turn}`);
});

test('gamepad steering deadzone suppresses small stick drift', () => {
  const pad = { axes: [0.08], buttons: Array.from({ length: 8 }, () => ({ value: 0, pressed: false })) };
  const game = createGame([pad]);
  game.start(); game.elements.mode.selectedIndex = 1; game.step(50);
  assert.ok(Math.abs(game.state().turn) < 0.0001, `small stick drift escaped the deadzone: ${game.state().turn}`);
});

test('gyro steering uses absolute orientation in portrait and landscape', () => {
  const game = createGame();game.start();game.elements.mode.selectedIndex = 4;
  game.orientation(0, 0);game.orientation(0, 20);game.step(50);
  let state=game.state();
  assert.ok(state.gyroInput > .9, `portrait gyro input was not captured: ${state.gyroInput}`);
  assert.ok(state.turn > 0, `portrait gyro did not steer: ${state.turn}`);
  game.screenAngle(90);game.orientation(0, 0);game.orientation(20, 0);game.step(100);
  state=game.state();
  assert.ok(state.gyroInput > .9, `landscape gyro input was not captured: ${state.gyroInput}`);
  assert.ok(state.turn > 0, `landscape gyro did not steer: ${state.turn}`);
});

test('full lap saves and reloads a 10 m best-lap reference', () => {
  const storage = new Map();
  const game = createGame([], storage); game.start(); game.key('ArrowUp', true);
  for (let i = 1; i <= 2400 && game.state().lap < 2; i++) game.step(i * 50);
  let state = game.state();
  assert.equal(state.lap, 2, `full lap did not finish; distance=${state.d}`);
  const raw = storage.get('spa26.pb1');
  assert.ok(raw, 'best lap was not saved');
  const samples = JSON.parse(raw);
  assert.equal(samples.length, 702, `expected 701 distance samples plus finish, got ${samples.length}`);
  assert.equal(samples[0], 0, 'lap reference must begin at zero');
  assert.ok(samples.every((time, i) => Number.isFinite(time) && (!i || time > samples[i - 1])), 'lap sample times must be finite and increasing');
  const reloaded = createGame([], storage);
  assert.ok(Math.abs(reloaded.state().best - samples[701]) < 1e-9, 'best lap did not reload from storage');

  const blocked = createGame([], new Map(), true); blocked.start(); blocked.key('ArrowUp', true);
  for (let i = 1; i <= 2400 && blocked.state().lap < 2; i++) blocked.step(i * 50);
  assert.equal(blocked.state().lap, 2, 'blocked storage should not prevent completing a lap');
});

test('direction changes stay consistent at 30, 60 and 120 Hz',()=>{
 const results=[30,60,120].map(fps=>{
  const game=createGame();game.start();game.set({v:50,d:25});
  for(let i=0;i<fps*2;i++){
   game.key('ArrowRight',i<fps/2);game.key('ArrowLeft',i>=fps/2&&i<fps);
   game.step((i+1)*1000/fps);
  }
  return game.state()
 });
 for(const s of results){
  assert(Math.abs(s.x-results[0].x)<.12);
  assert(Math.abs(s.d-results[0].d)<.25);
  assert(Math.abs(s.turn)<.01)
 }
});

test('barriers allow runoff, rebound on impact and release on both sides',()=>{
 for(const side of [-1,1]){
  const game=createGame();game.start();
  game.set({v:48,x:side*10.2,slip:side*4,d:60});
  game.step(10);
  assert(game.state().x*side>10.2 && !game.state().impact);
  game.set({v:48,x:side*11.01,slip:side*8});
  game.step(20);
  const hit=game.state();
  assert(hit.x*side<=11.021 && hit.slip*side<0 && hit.v<45 && hit.impact>0);
  game.key(side>0?'ArrowLeft':'ArrowRight',true);
  advance(game,20,50,20);
  assert(game.state().x*side<10 && !game.state().impact)
 }
});

test('launch revs rise and all seven upshifts drop RPM at 30, 60 and 120 Hz',()=>{
  for(const hz of [30,60,120]){
    const game=createGame();
    game.start();game.key('ArrowUp',true);
    let last=game.state(),shifts=0,checkAt=-1,before=0,early=0,late=0;
    for(let i=1;i<=hz*12;i++){
      // Keep the car on a straight to isolate the shift schedule from impacts.
      game.set({d:80,x:0,slip:0});
      game.step(i*1000/hz);
      const now=game.state();
      if(now.v<5)early=now.rpm;
      if(now.v<14)late=now.rpm;
      assert(now.rpm>=3900 && now.rpm<=12400);
      if(now.selectedGear!==last.selectedGear){
        assert.equal(now.selectedGear,last.selectedGear+1);
        assert(last.rpm>11500 && last.rpm<12100,'early or late shift at '+last.rpm);
        before=last.rpm;checkAt=i+Math.round(hz*.1);shifts++
      }
      if(i===checkAt)assert(now.rpm<before-650,'RPM should fall when shifting up');
      last=now;
    }
    assert(late>early+700,'revs must keep climbing from 18–50 km/h');
    assert.equal(shifts,7);
  }
});
test('manual downshift is rejected when the lower gear would over-rev',()=>{
  const game=createGame();
  game.start();game.elements.manual.checked=true;
  game.elements.up.onclick();game.set({v:34});game.elements.down.onclick();
  assert.equal(game.state().selectedGear,2);
  game.set({v:28});game.elements.down.onclick();
  assert.equal(game.state().selectedGear,1);
});
