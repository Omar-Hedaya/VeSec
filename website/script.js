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

function initScrollReveal() {
  const items = document.querySelectorAll('.reveal');
  if (!items.length) return;

  const prefersReduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (prefersReduced || !('IntersectionObserver' in window)) {
    items.forEach((el) => el.classList.add('is-visible'));
    return;
  }

  document.documentElement.classList.add('js-ready');
  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-visible');
          observer.unobserve(entry.target);
        }
      }
    },
    { threshold: 0.12, rootMargin: '0px 0px -24px 0px' },
  );

  items.forEach((el) => observer.observe(el));
}

function initBackToTop() {
  const btn = document.getElementById('back-to-top');
  if (!btn) return;

  const onScroll = () => {
    btn.classList.toggle('visible', window.scrollY > 360);
  };
  window.addEventListener('scroll', onScroll, { passive: true });
  onScroll();

  btn.addEventListener('click', () => {
    window.scrollTo({ top: 0, behavior: 'smooth' });
  });
}

function initCopyReleaseLink() {
  const btn = document.getElementById('copy-release-btn');
  const label = document.getElementById('copy-release-label');
  if (!btn || !label) return;

  btn.addEventListener('click', async () => {
    const url = btn.dataset.copyUrl || FALLBACK_URL;
    try {
      await navigator.clipboard.writeText(url);
      btn.classList.add('copied');
      label.textContent = 'تم نسخ الرابط';
    } catch (_) {
      label.textContent = 'تعذر النسخ';
    }
    window.setTimeout(() => {
      btn.classList.remove('copied');
      label.textContent = 'نسخ رابط الإصدار';
    }, 2000);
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
  const copyBtn = document.getElementById('copy-release-btn');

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
    if (copyBtn) {
      copyBtn.dataset.copyUrl = releasePage;
    }

    const androidAsset = pickAndroidAsset(release.assets);
    const windowsAsset = pickWindowsAsset(release.assets);

    setHref('hero-android-btn', androidAsset?.browser_download_url || releasePage);
    setHref('dl-android-btn', androidAsset?.browser_download_url || releasePage);
    setHref('hero-windows-btn', windowsAsset?.browser_download_url || releasePage);
    setHref('dl-windows-btn', windowsAsset?.browser_download_url || releasePage);

    if (androidAsset && androidLabel) {
      androidLabel.textContent = androidAsset.name;
    }
    if (windowsAsset && windowsLabel) {
      windowsLabel.textContent = windowsAsset.name;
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
  initScrollReveal();
  initBackToTop();
  initCopyReleaseLink();
  void loadLatestRelease();
});
