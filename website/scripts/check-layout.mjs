import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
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
