import { readFileSync } from 'node:fs';
import { defineConfig } from 'vite';

// The existing source page remains directly playable via a static server.
// Only Vite replaces its Three.js CDN import map with npm module resolution.
export default defineConfig({
  base: './',
  define: { 'import.meta.env.VITE_SPLIT_MODEL': JSON.stringify(process.env.PAGES_PARTS === '1') },
  plugins: [{
    name: 'formula-gt-static-compatibility',
    transformIndexHtml: {
      order: 'pre',
      handler(html) {
        return html.replace(/<script type="importmap">[^<]*<\/script>/, '');
      }
    },
    buildStart() {
      const model = Buffer.concat(Array.from({ length: 17 }, (_, i) =>
        readFileSync(new URL('./cars/w11-' + String(i).padStart(2, '0'), import.meta.url))));
      if (model.length !== 16356436 || model.readUInt32LE(8) !== model.length)
        throw new Error('Incomplete Mercedes GLB');
      if (process.env.PAGES_PARTS === '1') {
        for (let i = 0; i < 17; i++) {
          this.emitFile({ type: 'asset', fileName: 'cars/w11-' + String(i).padStart(2, '0'),
            source: model.subarray(i * 1000000, (i + 1) * 1000000) });
        }
      } else this.emitFile({ type: 'asset', fileName: 'cars/w11.glb', source: model });
      // The classic engine script fetches this file relative to the page.
      this.emitFile({
        type: 'asset',
        fileName: 'spa-engine.wav',
        source: readFileSync(new URL('./spa-engine.wav', import.meta.url))
      });
    }
  }]
});
