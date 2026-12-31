import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const scriptSource = fs.readFileSync(path.join(__dirname, 'script.js'), 'utf8');

const sandbox = {
  console,
  URL,
  RegExp,
  Array,
  Object,
  String,
  Number,
  Math,
  Date,
  setTimeout: () => 0,
  clearTimeout: () => {},
  navigator: { userAgent: '', clipboard: { writeText: async () => {} } },
  window: { addEventListener: () => {}, setTimeout: () => 0, open: () => {} },
  document: {
    readyState: 'loading',
    addEventListener: () => {},
    getElementById: () => null,
    querySelector: () => null,
    querySelectorAll: () => [],
  },
  fetch: async () => {
    throw new Error('fetch should not be called in unit test');
  },
};

vm.runInNewContext(scriptSource, sandbox, { filename: 'script.js' });

const { pickAndroidAsset, pickWindowsAsset, extractCleanVersion } = sandbox;

const sampleRelease = {
  tag_name: 'rolling-main',
  name: 'VeSec v1.19.31',
  assets: [
    {
      name: 'vesec-rolling-main-android-arm64.apk',
      browser_download_url: 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/vesec-rolling-main-android-arm64.apk',
    },
    {
      name: 'VeSec-v1.19.31-arm64.apk',
      browser_download_url: 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/VeSec-v1.19.31-arm64.apk',
    },
    {
      name: 'VeSec-v1.19.29-arm64.apk',
      browser_download_url: 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/VeSec-v1.19.29-arm64.apk',
    },
    {
      name: 'vesec-rolling-main-windows-x64.zip',
      browser_download_url: 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/vesec-rolling-main-windows-x64.zip',
    },
    {
      name: 'VeSec-v1.19.31-Windows.zip',
      browser_download_url: 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/VeSec-v1.19.31-Windows.zip',
    },
    {
      name: 'VeSec-v1.19.31-Setup.exe',
      browser_download_url: 'https://github.com/Omar-Hedaya/VeSec/releases/download/rolling-main/VeSec-v1.19.31-Setup.exe',
    },
    {
      name: 'Source code (zip)',
      browser_download_url: 'https://github.com/Omar-Hedaya/VeSec/archive/refs/tags/rolling-main.zip',
    },
  ],
};

const version = extractCleanVersion(sampleRelease);
assert.equal(version, '1.19.31', 'should extract clean version');

const androidAsset = pickAndroidAsset(sampleRelease.assets, version);
assert.equal(androidAsset?.name, 'VeSec-v1.19.31-arm64.apk', 'should pick versioned non-rolling Android APK');

const windowsAsset = pickWindowsAsset(sampleRelease.assets, version);
assert.equal(windowsAsset?.name, 'VeSec-v1.19.31-Setup.exe', 'should pick versioned non-rolling Windows Setup.exe');

const windowsZipOnly = sampleRelease.assets.filter((a) => !a.name.endsWith('.exe'));
const windowsZipAsset = pickWindowsAsset(windowsZipOnly, version);
assert.equal(windowsZipAsset?.name, 'VeSec-v1.19.31-Windows.zip', 'should fall back to versioned non-rolling Windows.zip');

console.log('ALL WEBSITE ASSET PICKER TESTS PASSED');
