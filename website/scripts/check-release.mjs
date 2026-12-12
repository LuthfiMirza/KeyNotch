import assert from 'node:assert/strict';
import { loadRelease } from '../src/scripts/release.ts';

const storage = new Map();
Object.defineProperty(globalThis, 'sessionStorage', {
  value: { getItem: (key) => storage.get(key), setItem: (key, value) => storage.set(key, value) },
});
const url = 'https://github.com/LuthfiMirza/KeyNotch/releases/download/v1.0.0/KeyNotch.dmg';
const digest = 'a'.repeat(64);
const asset = { name: 'KeyNotch.dmg', size: 1024, browser_download_url: url, digest: `sha256:${digest}` };
const release = {
  draft: false,
  prerelease: false,
  tag_name: 'v1.0.0',
  published_at: '2026-12-07T00:00:00Z',
  assets: [asset, { ...asset, browser_download_url: 'https://example.com/KeyNotch.dmg' }],
};
let hits = 0;
globalThis.fetch = async (target, options) => {
  hits++;
  assert.equal(target, 'https://api.github.com/repos/LuthfiMirza/KeyNotch/releases?per_page=100');
  assert.equal(options.credentials, 'omit');
  return Response.json([
    { ...release, tag_name: 'v0.9.0', published_at: '2026-10-01T00:00:00Z' },
    { ...release, tag_name: 'v2.0.0', published_at: '2026-12-08T00:00:00Z', prerelease: true },
    release,
    { ...release, tag_name: 'v1.1.0', published_at: '2026-12-08T00:00:00Z', assets: [] },
  ]);
};
assert.deepEqual(await loadRelease(), {
  version: release.tag_name,
  date: release.published_at,
  assets: [{ name: asset.name, url, bytes: asset.size, digest }],
});
assert.ok(await loadRelease());
assert.equal(hits, 1);

storage.clear();
globalThis.fetch = async () => Response.json([]);
assert.equal(await loadRelease(), undefined);
for (const status of [404, 403]) {
  globalThis.fetch = async () => new Response(null, { status });
  assert.equal(await loadRelease(), undefined);
}
console.log('Release check passed for no-release and rate-limit fallbacks, asset validation, and cache.');
