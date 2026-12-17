import { defineConfig } from 'tsup';

// Bundle EVERYTHING into one file so the repo runs with plain `node`
// right after `git clone` (no npm install, no Bun).
export default defineConfig({
  entry: { server: 'src/server.ts' },
  format: ['cjs'],
  outExtension: () => ({ js: '.cjs' }),
  platform: 'node',
  target: 'node18',
  outDir: 'dist',
  clean: true,
  bundle: true,
  noExternal: [/.*/],
  external: ['bufferutil', 'utf-8-validate'],
  sourcemap: false,
  minify: false,
  splitting: false,
  dts: false,
});
