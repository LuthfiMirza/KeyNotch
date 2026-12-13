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
  assert.equal([...html.matchAll(/<svg class="header-brand-mark"[^>]*width="48" height="32" aria-hidden="true"/g)].length, 1, page);
  assert.equal([...html.matchAll(/<svg class="brand-mark chew"[^>]*aria-hidden="true"/g)].length, 1, page);
  for (const cardClass of ['chap', 'story-card']) {
    const chapterPattern = new RegExp(`<article class="${cardClass}" data-chapter="([^"]+)"`, 'g');
    assert.deepEqual([...html.matchAll(chapterPattern)].map((match) => match[1]), chapterOrder, page);
  }

  const galleryTabs = [...html.matchAll(/<article [^>]*data-gallery-panel[^>]*><h3[^>]*>([^<]+)<\/h3>/g)];
  assert.deepEqual(galleryTabs.map((match) => match[1]), ['Kontrol', 'Musik', 'Catatan', 'Perangkat', 'Shelf', 'AI', 'Widget', 'Tugas'], page);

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

for (const prefix of ['', 'id/']) {
  const download = read(`${prefix}download/index.html`);
  const changelog = read(`${prefix}whats-new/index.html`);
  const help = read(`${prefix}help/index.html`);
  const privacy = read(`${prefix}privacy/index.html`);
  assert.match(download, /data-release-pending/);
  assert.match(download, /github\.com\/LuthfiMirza\/KeyNotch\/releases/);
  assert.match(download, /xattr -dr com\.apple\.quarantine \/Applications\/KeyNotch\.app/);
  assert.match(changelog, /<h2>v1\.0\.0<\/h2>/);
  assert.equal([...help.matchAll(/<details\b/g)].length, 10, 'Mobile nav and nine FAQ entries');
  assert.match(help, /Option \+ Shift \+ T/);
  assert.match(privacy, /<time datetime="2026-12-13"/);
  assert.match(privacy, /https:\/\/api\.anthropic\.com\/api\/oauth\/usage/);
  assert.match(privacy, /~\/Library\/Preferences\/com\.keynotch\.app\.plist/);
  for (const [name, html] of [['download', download], ['whats-new', changelog], ['help', help], ['privacy', privacy]]) {
    let bytes = 0;
    const seen = new Set();
    for (const [, attrs, body] of html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/g)) {
      const src = attrs.match(/\bsrc="([^"]+)"/)?.[1];
      if (src && !seen.has(src)) {
        assert.ok(src.startsWith('/') && !src.startsWith('//'), `External script: ${src}`);
        bytes += gzipSync(read(src.slice(1))).length;
        seen.add(src);
      }
      if (body.trim()) bytes += gzipSync(body).length;
    }
    assert.ok(bytes <= 15_000, `${prefix}${name}: ${bytes} gzip bytes exceeds the content budget`);
    assert.doesNotMatch(html, /open source|>Donasi<|>Donate</i);
    console.log(`${prefix}${name}: ${bytes} bytes gzip.`);
  }
}
