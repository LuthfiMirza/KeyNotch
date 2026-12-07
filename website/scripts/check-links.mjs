import assert from 'node:assert/strict';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import config from '../astro.config.mjs';

const dist = new URL('../dist/', import.meta.url);
const site = new URL(config.site);
const files = new Set(readdirSync(dist, { recursive: true }).filter((file) => statSync(new URL(file, dist)).isFile()));
const html = new Map([...files].filter((file) => file.endsWith('.html')).map((file) =>
  [file, readFileSync(new URL(file, dist), 'utf8')],
));
const publicPages = new Set();
let localLinks = 0;

function checkLocal(value, from) {
  const url = new URL(value.replaceAll('&amp;', '&'), from);
  if (url.origin !== site.origin) return;

  const relative = decodeURIComponent(url.pathname).slice(1);
  const target = [relative, `${relative.replace(/\/$/, '')}/index.html`.replace(/^\//, '')]
    .find((name) => files.has(name));
  assert.ok(target, `Missing ${url.pathname}, linked from ${from.pathname}`);
  if (url.hash) {
    const fragment = decodeURIComponent(url.hash.slice(1));
    const ids = [...(html.get(target) ?? '').matchAll(/\bid="([^"]+)"/g)].map(([, id]) => id);
    assert.ok(ids.includes(fragment), `Missing fragment ${url.href}, linked from ${from.pathname}`);
  }
  localLinks++;
}

for (const [file, source] of html) {
  const url = new URL(file.replace(/index\.html$/, ''), site);
  const markup = source.replace(/<(?:script|style)\b[^>]*>[\s\S]*?<\/(?:script|style)>/g, (match) =>
    match.slice(0, match.indexOf('>') + 1),
  );
  const refs = /<(?:a|link|script|img)\b[^>]*?\s(?:href|src)="([^"]+)"/g;
  for (const [, value] of markup.matchAll(refs)) checkLocal(value, url);

  if (file === '404.html') continue;
  publicPages.add(url.href);
  const lang = file.startsWith('id/') ? 'id' : 'en';
  const imageUrl = new URL(`/og-${lang}.png`, site).href;
  assert.ok(source.includes(`<meta property="og:image" content="${imageUrl}">`), file);
  assert.ok(source.includes(`<meta name="twitter:image" content="${imageUrl}">`), file);
  checkLocal(imageUrl, url);
}

for (const lang of ['en', 'id']) {
  const png = readFileSync(new URL(`og-${lang}.png`, dist));
  assert.equal(png.toString('ascii', 12, 16), 'IHDR');
  assert.deepEqual([png.readUInt32BE(16), png.readUInt32BE(20)], [1200, 630]);
  assert.ok(png.length < 200_000);
}

const sitemap = new URL('/sitemap-index.xml', site);
const robots = readFileSync(new URL('robots.txt', dist), 'utf8');
assert.ok(robots.includes(`Sitemap: ${sitemap.href}`));
const index = readFileSync(new URL('sitemap-index.xml', dist), 'utf8');
const listed = new Set();
for (const [, shard] of index.matchAll(/<loc>([^<]+)<\/loc>/g)) {
  checkLocal(shard, sitemap);
  const url = new URL(shard);
  const xml = readFileSync(new URL(url.pathname.slice(1), dist), 'utf8');
  for (const [, page] of xml.matchAll(/<loc>([^<]+)<\/loc>/g)) {
    checkLocal(page, sitemap);
    listed.add(page);
  }
}
assert.deepEqual(listed, publicPages);
console.log(`Link check passed for ${localLinks} internal references, 10 sitemap routes and both sharing images.`);
