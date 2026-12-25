// Puts the whole tuner in one page. Run: npm install && npm run build
// It is saved in both docs/ and the main folder, so GitHub Pages can be set to either one.
import { build } from 'esbuild';
import { createHash } from 'node:crypto';
import { copyFileSync, readFileSync, writeFileSync } from 'node:fs';
const js = (await build({ entryPoints: ['src/app.jsx'], bundle: true, minify: true, write: false, target: 'safari16', format: 'iife', jsx: 'automatic', jsxImportSource: 'preact' })).outputFiles[0].text.replaceAll('</script', '<\\/script');
// One design pixel is 0.1rem, so the screen can be scaled in one place. PX is left alone.
const css = readFileSync('src/style.css', 'utf8').replace(/(\d*\.?\d+)px/g, (_, n) => `${+(n / 10).toFixed(4)}rem`);
const html = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Uke Tuner</title>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, viewport-fit=cover">
<meta name="description" content="A free ukulele tuner that works offline.">
<meta name="theme-color" content="#F1F7F5">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="Uke Tuner">
<meta name="apple-mobile-web-app-status-bar-style" content="default">
<link rel="apple-touch-icon" href="icon-180.png">
<link rel="icon" href="icon-180.png">
<link rel="manifest" href="manifest.webmanifest">
<style>${css}</style>
</head>
<body><div id="app"></div><script>${js}</script></body>
</html>
`;
writeFileSync('../docs/index.html', html);
writeFileSync('../docs/manifest.webmanifest', JSON.stringify({ name: 'Uke Tuner', short_name: 'Uke Tuner', id: './', start_url: './', scope: './', display: 'standalone', background_color: '#F1F7F5', theme_color: '#F1F7F5', icons: [{ src: 'icon-180.png', sizes: '180x180', type: 'image/png' }, { src: 'icon-512.png', sizes: '512x512', type: 'image/png' }] }, null, 1));
const version = createHash('sha256').update(html).digest('hex').slice(0, 10);
writeFileSync('../docs/sw.js', `// Keeps a copy of the tuner on the phone, so it opens without internet.
const CACHE = 'uke-tuner-${version}';
const FILES = ['./', 'manifest.webmanifest', 'icon-180.png', 'icon-512.png'];
self.addEventListener('install', (e) => e.waitUntil(caches.open(CACHE).then((c) => c.addAll(FILES.map((f) => new Request(f, { cache: 'reload' })))).then(() => self.skipWaiting())));
self.addEventListener('activate', (e) => e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k.startsWith('uke-tuner-') && k !== CACHE).map((k) => caches.delete(k)))).then(() => self.clients.claim())));
self.addEventListener('fetch', (e) => {
  if (e.request.method !== 'GET' || !e.request.url.startsWith(self.registration.scope)) return;
  e.respondWith(caches.open(CACHE).then((c) => c.match(e.request.mode === 'navigate' ? './' : e.request, { ignoreSearch: true })).then((hit) => hit || fetch(e.request)));
});
`);
writeFileSync('../docs/.nojekyll', '');
for (const f of ['index.html', 'manifest.webmanifest', 'sw.js', '.nojekyll', 'icon-180.png', 'icon-512.png']) copyFileSync(`../docs/${f}`, `../${f}`);
console.log(`docs/index.html ${(html.length / 1024).toFixed(0)} KB, version ${version}`);
