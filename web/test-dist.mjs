import assert from 'node:assert/strict';
import { chromium } from 'playwright';
import { preview } from 'vite';

const server = await preview({ base: '/race/', preview: { host: '127.0.0.1', port: 0 } });
const root = 'http://127.0.0.1:' + server.httpServer.address().port + '/race/';
try {
  for (const gpu of [false, true]) {
    const browser = await chromium.launch({
      executablePath: process.env.CHROMIUM,
      args: gpu ? ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] : ['--disable-webgl']
    });
    try {
      const errors = [];
      const page = await browser.newPage({ viewport: { width: 852, height: 393 }, isMobile: true, hasTouch: true });
      page.on('pageerror', e => errors.push(e.message));
      page.on('response', r => { if (r.status() >= 400) errors.push(r.url()); });
      await page.route('**/*', route => {
        if (route.request().url().startsWith(root)) return route.continue();
        errors.push(route.request().url());
        return route.abort();
      });
      page.on('console', msg => { if (msg.type() === 'warning' || msg.type() === 'error') console.log(msg.text()); });
      await page.goto(root);
      assert.deepEqual(errors, []);
      await page.waitForFunction(mode => window.lastView === mode, gpu ? 'gpu' : 'cpu');
      await page.tap('#go');
      await page.keyboard.down('ArrowUp');
      await page.waitForFunction(() => v > 1 && run);
      await page.keyboard.up('ArrowUp');
      if (process.env.SHOTS) await page.screenshot({ path: process.env.SHOTS + (gpu ? '/gpu.png' : '/cpu.png') });
      assert.equal(await page.evaluate(() => window.lastView), gpu ? 'gpu' : 'cpu');
      assert.equal(await page.evaluate(() => window.showLine), true);
      await page.evaluate(() => { d=145; v=65; });
      await page.waitForFunction(() => d>146 && d<210);
      if (process.env.SHOTS) await page.screenshot({ path: process.env.SHOTS + (gpu ? '/bend-gpu.png' : '/bend-cpu.png') });
      await page.tap('#pause');
      await page.tap('#openSetup');
      await page.uncheck('#coach');
      await page.tap('#done');
      await page.tap('#go');
      await page.waitForFunction(() => run && !window.showLine);
      await page.reload();
      await page.waitForFunction(mode => window.lastView === mode, gpu ? 'gpu' : 'cpu');
      assert.equal(await page.isChecked('#coach'), false);
      assert.equal(await page.evaluate(() => window.showLine), false);
      assert.deepEqual(errors, []);
      console.log('PASS nested production drive', gpu ? 'WebGL2' : 'CPU');
    } finally {
      await browser.close();
    }
  }
} finally {
  server.httpServer.close();
}
