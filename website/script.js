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

async function loadLatestRelease() {
  const versionLabel = document.getElementById('version-label');
  const releaseNotesLink = document.getElementById('release-notes-link');
  const downloadMeta = document.getElementById('download-meta');
  const androidLabel = document.getElementById('dl-android-label');
  const windowsLabel = document.getElementById('dl-windows-label');

  try {
    const res = await fetch(RELEASE_API, {
      headers: { Accept: 'application/vnd.github+json' },
    });
    if (!res.ok) {
      throw new Error(`HTTP ${res.status}`);
    }

    const release = await res.json();
    const versionText = release.name || release.tag_name || 'أحدث إصدار';
    const releasePage = release.html_url || FALLBACK_URL;

    if (versionLabel) {
      versionLabel.textContent = versionText;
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

    if (androidAsset && androidLabel) {
      androidLabel.textContent = `Android APK • ${androidAsset.name}`;
    }
    if (windowsAsset && windowsLabel) {
      windowsLabel.textContent = `Windows x64 • ${windowsAsset.name}`;
    }
    if (downloadMeta) {
      downloadMeta.textContent = `الإصدار الحالي المتاح: ${versionText}`;
    }
  } catch (_) {
    if (versionLabel) {
      versionLabel.textContent = 'أحدث إصدار';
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
