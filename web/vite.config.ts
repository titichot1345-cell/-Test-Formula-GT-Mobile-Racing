import { readFileSync } from 'node:fs';
import { defineConfig } from 'vite';

// The existing source page remains directly playable via a static server.
// Only Vite replaces its Three.js CDN import map with npm module resolution.
export default defineConfig({
  base: './',
  plugins: [{
    name: 'formula-gt-static-compatibility',
    transformIndexHtml: {
      order: 'pre',
      handler(html) {
        return html.replace(/<script type="importmap">[^<]*<\/script>/, '');
      }
    },
    buildStart() {
      // The classic engine script fetches this file relative to the page.
      this.emitFile({
        type: 'asset',
        fileName: 'spa-engine.wav',
        source: readFileSync(new URL('./spa-engine.wav', import.meta.url))
      });
    }
  }]
});
