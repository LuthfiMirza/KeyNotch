export const releaseEndpoint = 'https://api.github.com/repos/LuthfiMirza/KeyNotch/releases?per_page=100';
const releasePath = '/luthfimirza/keynotch/releases/download/';
const cacheKey = 'keynotch:latest-release';

function parseRelease(value: unknown) {
  if (!value || typeof value !== 'object') return;
  const release = value as Record<string, unknown>;
  if (release.draft !== false || release.prerelease !== false ||
      typeof release.tag_name !== 'string' || !release.tag_name.trim() ||
      typeof release.published_at !== 'string' || !Number.isFinite(Date.parse(release.published_at)) ||
      !Array.isArray(release.assets)) return;

  const assets = release.assets.flatMap((value: unknown) => {
    if (!value || typeof value !== 'object') return [];
    const asset = value as Record<string, unknown>;
    if (typeof asset.name !== 'string' || !/\.dmg$/i.test(asset.name) ||
        typeof asset.browser_download_url !== 'string' || typeof asset.size !== 'number' ||
        !Number.isSafeInteger(asset.size) || asset.size <= 0) return [];

    let url: URL;
    try { url = new URL(asset.browser_download_url); } catch { return []; }
    if (url.origin !== 'https://github.com' || url.username || url.password ||
        !url.pathname.toLowerCase().startsWith(releasePath) ||
        !/\.dmg$/i.test(url.pathname) || url.search || url.hash) return [];
    const digest = typeof asset.digest === 'string' && /^sha256:[a-f0-9]{64}$/i.test(asset.digest)
      ? asset.digest.slice(7).toLowerCase() : '';
    return [{ name: asset.name, url: url.href, bytes: asset.size, digest }];
  });

  if (assets.length) return { version: release.tag_name, date: release.published_at, assets };
}

export async function loadRelease() {
  try {
    const entry = JSON.parse(sessionStorage.getItem(cacheKey) ?? 'null');
    if (entry && entry.expires > Date.now()) {
      const cached = parseRelease(entry.data);
      if (cached) return cached;
    }
  } catch {
    // The download page works when storage is blocked.
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 6000);
  try {
    const response = await fetch(releaseEndpoint, {
      credentials: 'omit',
      signal: controller.signal,
    });
    if (!response.ok) return;
    const data: unknown = await response.json();
    if (!Array.isArray(data)) return;

    let newest: ReturnType<typeof parseRelease>;
    let snapshot: unknown;
    for (const entry of data) {
      const candidate = parseRelease(entry);
      if (candidate && (!newest || Date.parse(candidate.date) > Date.parse(newest.date))) {
        newest = candidate;
        snapshot = entry;
      }
    }
    if (newest) {
      try {
        sessionStorage.setItem(cacheKey, JSON.stringify({ data: snapshot, expires: Date.now() + 300_000 }));
      } catch {
        // Caching is optional.
      }
    }
    return newest;
  } catch {
    // The pre-rendered Releases link remains available.
  } finally {
    clearTimeout(timeout);
  }
}
