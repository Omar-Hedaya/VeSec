const REPO = 'Omar-Hedaya/VeSec';
const RELEASE_API = `https://api.github.com/repos/${REPO}/releases/latest`;
const FALLBACK_URL = `https://github.com/${REPO}/releases/latest`;

function initMobileMenu() {
  const toggle = document.querySelector('.menu-toggle');
  const nav = document.getElementById('primary-nav');
  if (!toggle || !nav) return;

  toggle.addEventListener('click', () => {
    const isOpen = nav.classList.toggle('open');
    toggle.setAttribute('aria-expanded', String(isOpen));
  });

  nav.querySelectorAll('a').forEach((link) => {
    link.addEventListener('click', () => {
      nav.classList.remove('open');
      toggle.setAttribute('aria-expanded', 'false');
    });
  });
}

function pickAndroidAsset(assets) {
  if (!Array.isArray(assets)) return null;
  const apks = assets.filter((a) => typeof a?.name === 'string' && a.name.toLowerCase().endsWith('.apk'));
  return apks.find((a) => a.name.toLowerCase().includes('arm64')) || apks[0] || null;
}

function pickWindowsAsset(assets) {
  if (!Array.isArray(assets)) return null;
  const lower = (a) => (typeof a?.name === 'string' ? a.name.toLowerCase() : '');
  return (
    assets.find((a) => lower(a).endsWith('.exe') && lower(a).includes('setup')) ||
    assets.find((a) => lower(a).endsWith('.exe')) ||
    assets.find((a) => lower(a).endsWith('.zip') && lower(a).includes('windows')) ||
    null
  );
}

function setHref(id, url) {
  const el = document.getElementById(id);
  if (el && url) {
    el.href = url;
  }
}

function extractCleanVersion(release) {
  const candidates = [release?.name, release?.tag_name];
  for (const raw of candidates) {
    if (typeof raw !== 'string') continue;
    const match = raw.match(/v?(\d+\.\d+\.\d+)/i);
    if (match) return match[1];
  }
  return null;
}

function setButtonText(id, text) {
  const el = document.getElementById(id);
  if (!el) return;
  const span = el.querySelector('span');
  if (span) {
    span.textContent = text;
  } else {
    el.textContent = text;
  }
}

async function loadLatestRelease() {
  const versionLabel = document.getElementById('version-label');
  const releaseNotesLink = document.getElementById('release-notes-link');
  const downloadMeta = document.getElementById('download-meta');

  try {
    const res = await fetch(RELEASE_API, {
      headers: { Accept: 'application/vnd.github+json' },
    });
    if (!res.ok) {
      throw new Error(`HTTP ${res.status}`);
    }

    const release = await res.json();
    const version = extractCleanVersion(release);
    const displayVersion = version ? `VeSec v${version}` : 'VeSec';
    const releasePage = release.html_url || FALLBACK_URL;

    if (versionLabel) {
      versionLabel.textContent = displayVersion;
    }
    if (releaseNotesLink) {
      releaseNotesLink.href = releasePage;
    }

    const androidAsset = pickAndroidAsset(release.assets);
    const windowsAsset = pickWindowsAsset(release.assets);

    setHref('hero-android-btn', androidAsset?.browser_download_url || releasePage);
    setHref('dl-android-btn', androidAsset?.browser_download_url || releasePage);
    setHref('hero-windows-btn', windowsAsset?.browser_download_url || releasePage);
    setHref('dl-windows-btn', windowsAsset?.browser_download_url || releasePage);

    const androidText = `تحميل ${displayVersion} (Android)`;
    const windowsText = `تحميل ${displayVersion} (Windows)`;
    setButtonText('hero-android-btn', androidText);
    setButtonText('dl-android-label', androidText);
    setButtonText('hero-windows-btn', windowsText);
    setButtonText('dl-windows-label', windowsText);

    if (downloadMeta) {
      downloadMeta.textContent = displayVersion;
    }
  } catch (_) {
    if (versionLabel) {
      versionLabel.textContent = 'VeSec';
    }
    if (downloadMeta) {
      downloadMeta.textContent = 'يمكنك تحميل أحدث إصدار مباشرة من صفحة الإصدارات على GitHub.';
    }
    setHref('hero-android-btn', FALLBACK_URL);
    setHref('dl-android-btn', FALLBACK_URL);
    setHref('hero-windows-btn', FALLBACK_URL);
    setHref('dl-windows-btn', FALLBACK_URL);
    setHref('release-notes-link', FALLBACK_URL);
  }
}

document.addEventListener('DOMContentLoaded', () => {
  const yearEl = document.getElementById('year');
  if (yearEl) {
    yearEl.textContent = String(new Date().getFullYear());
  }
  initMobileMenu();
  void loadLatestRelease();
});
