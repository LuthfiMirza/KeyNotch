import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { gzipSync } from 'node:zlib';
import config from '../astro.config.mjs';

const read = (file) => readFileSync(new URL(`../dist/${file}`, import.meta.url), 'utf8');
const sitemap = read('sitemap-0.xml');

for (const route of ['', 'download/', 'whats-new/', 'help/', 'privacy/']) {
  const en = new URL(route, config.site).href;
  const id = new URL(`id/${route}`, config.site).href;

  for (const [lang, prefix, canonical, switchPath] of [
    ['en', '', en, `/id/${route}`],
    ['id', 'id/', id, `/${route}`],
  ]) {
    const html = read(`${prefix}${route}index.html`);
    assert.ok(html.includes(`<html lang="${lang}">`), canonical);
    assert.ok(html.includes(`<link rel="canonical" href="${canonical}">`), canonical);
    assert.ok(html.includes(`<a class="language" href="${switchPath}"`), canonical);
    assert.ok(sitemap.includes(`<loc>${canonical}</loc>`), canonical);

    for (const [alternate, href] of [['en', en], ['id', id], ['x-default', en]]) {
      assert.ok(html.includes(`<link rel="alternate" hreflang="${alternate}" href="${href}">`), canonical);
    }
  }
}

const errorPage = read('404.html');
assert.ok(errorPage.includes('<meta name="robots" content="noindex">'));
assert.match(errorPage, /<section lang="id"/);
assert.doesNotMatch(sitemap, /404\.html/);
console.log('Layout check passed for 10 localized routes, sitemap and 404.');

const chapterOrder = ['music', 'lyrics', 'vol', 'mag', 'shelf', 'daily', 'full'];
// ponytail: count all emitted JS as a safe upper bound until other pages have large bundles.
const assets = readdirSync(new URL('../dist/', import.meta.url), { recursive: true })
  .filter((file) => file.endsWith('.js'));
const assetBytes = assets.reduce((sum, file) => sum + gzipSync(read(file)).length, 0);

for (const page of ['index.html', 'id/index.html']) {
  const html = read(page);
  for (const cardClass of ['chap', 'story-card']) {
    const chapterPattern = new RegExp(`<article class="${cardClass}" data-chapter="([^"]+)"`, 'g');
    assert.deepEqual([...html.matchAll(chapterPattern)].map((match) => match[1]), chapterOrder, page);
  }

  let bytes = assetBytes;
  for (const [, attrs, body] of html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/g)) {
    const src = attrs.match(/\bsrc="([^"]+)"/)?.[1];
    if (src) {
      assert.ok(src.startsWith('/') && !src.startsWith('//'), `External script: ${src}`);
    }
    if (body.trim()) bytes += gzipSync(body).length;
  }
  assert.ok(bytes <= 80_000, `${page}: ${bytes} gzip bytes exceeds the Home budget`);
  console.log(`${page}: Home chapter order, local scripts, ${bytes} bytes gzip.`);
}
