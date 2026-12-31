import 'dart:async';
import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

enum UpdateCheckStatus { updateAvailable, upToDate, noReleasePublished, rateLimited, networkError, invalidResponse }

class UpdateCheckResult {
  final UpdateCheckStatus status;
  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final String releaseUrl;
  final String? assetDownloadUrl;
  final String? assetFileName;
  final String? expectedSha256;
  final String? sha256AssetUrl;
  final String? buildSha;
  final String? releaseName;
  final String releaseNotes;
  final int? statusCode;
  final int? latestVersionCode;
  final int? assetSizeBytes;
  final String? tagName;

  const UpdateCheckResult({
    this.status = UpdateCheckStatus.updateAvailable,
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    required this.releaseUrl,
    this.assetDownloadUrl,
    this.assetFileName,
    this.expectedSha256,
    this.sha256AssetUrl,
    this.buildSha,
    this.releaseName,
    this.releaseNotes = '',
    this.statusCode,
    this.latestVersionCode,
    this.assetSizeBytes,
    this.tagName,
  });

  /// Returns a clear user-facing identifier for the new release (e.g. `v1.19.3`),
  /// stripping any `rolling-main` prefix when a semantic version is available.
  String get displayVersionLabel {
    final shortSha = (buildSha != null && buildSha!.length >= 7) ? buildSha!.substring(0, 7) : buildSha;
    final cleanLatest = latestVersion.replaceFirst(RegExp(r'^rolling[-_]?main\s*', caseSensitive: false), '').trim();
    if (cleanLatest.isNotEmpty && !cleanLatest.toLowerCase().startsWith('rolling')) {
      return cleanLatest.startsWith('v') ? cleanLatest : 'v$cleanLatest';
    }
    if (releaseName != null && releaseName!.trim().isNotEmpty) {
      final semMatch = RegExp(r'v?(\d+\.\d+\.\d+)').firstMatch(releaseName!);
      if (semMatch != null) {
        return 'v${semMatch.group(1)}';
      }
      final stripped = releaseName!.replaceFirst(RegExp(r'rolling[-_]?main', caseSensitive: false), '').trim();
      if (stripped.isNotEmpty) return stripped;
    }
    return shortSha != null && shortSha.isNotEmpty ? shortSha : 'latest';
  }
}

/// Checks GitHub Releases API for newer versions of Omar-Hedaya/VeSec.
class UpdateCheckerHelper {
  UpdateCheckerHelper._();

  static const compiledBuildSha = String.fromEnvironment('VESEC_BUILD_SHA');
  static const compiledBuildNumber = String.fromEnvironment('VESEC_BUILD_NUMBER');
  static const compiledBuildVersion = String.fromEnvironment('VESEC_BUILD_VERSION');
  static const _apiUrl = 'https://api.github.com/repos/Omar-Hedaya/VeSec/releases/latest';
  static const _releasesListUrl = 'https://api.github.com/repos/Omar-Hedaya/VeSec/releases?per_page=10';
  static const _releasesPageUrl = 'https://github.com/Omar-Hedaya/VeSec/releases';
  static final _sha256Regex = RegExp(r'\b([a-fA-F0-9]{64})\b');
  static final _buildShaRegex = RegExp(r'build[\s_-]*sha\s*[:=]\s*([a-fA-F0-9]{7,40})', caseSensitive: false);
  static final _hexShaRegex = RegExp(r'^[a-fA-F0-9]{7,40}$');

  /// Formats the installed app version cleanly (e.g. `VeSec v1.19.26`).
  static String formatVersionDisplay(String version, String packageBuildNumber) {
    final raw = compiledBuildVersion.isNotEmpty ? compiledBuildVersion : version.trim();
    final clean = raw.startsWith('v') ? raw.substring(1) : raw;
    return clean.isEmpty ? 'VeSec' : 'VeSec v$clean';
  }

  /// Returns a normalized `<os>-<arch>` tag for the current device (e.g., `android-arm64`, `windows-x64`).
  static String detectTargetPlatformTag() {
    final abi = ffi.Abi.current();
    final arch = switch (abi) {
      ffi.Abi.androidArm64 || ffi.Abi.windowsArm64 || ffi.Abi.linuxArm64 || ffi.Abi.macosArm64 => 'arm64',
      ffi.Abi.androidArm || ffi.Abi.linuxArm => 'arm32',
      ffi.Abi.androidX64 || ffi.Abi.windowsX64 || ffi.Abi.linuxX64 || ffi.Abi.macosX64 => 'x64',
      _ => '',
    };
    if (Platform.isAndroid) {
      return arch.isNotEmpty ? 'android-$arch' : 'android';
    }
    if (Platform.isWindows) {
      return arch.isNotEmpty ? 'windows-$arch' : 'windows';
    }
    if (Platform.isLinux) {
      return arch.isNotEmpty ? 'linux-$arch' : 'linux';
    }
    if (Platform.isMacOS) {
      return arch.isNotEmpty ? 'macos-$arch' : 'macos';
    }
    return '';
  }

  static UpdateCheckResult _errorResult(UpdateCheckStatus status, String current, {int? statusCode}) {
    return UpdateCheckResult(
      status: status,
      currentVersion: current,
      latestVersion: current,
      hasUpdate: false,
      releaseUrl: _releasesPageUrl,
      statusCode: statusCode,
    );
  }

  /// Pure asset-selection helper for Android APKs, preferring exact `version.json`
  /// filenames (`android_asset` or `assets.androidArm64`) and then non-rolling
  /// APKs matching [platformTag] / arch.
  static ({String rawName, String url})? matchAndroidApkAsset(
    List<dynamic> assets, {
    String platformTag = 'android-arm64',
    Map<String, dynamic>? manifest,
  }) {
    final arch = platformTag.contains('-') ? platformTag.split('-').last : '';
    final otherArch = arch == 'arm64' ? 'x64' : (arch == 'x64' ? 'arm64' : '');
    final assetsByName = <String, ({String rawName, String url})>{};
    final apkCandidates = <({String rawName, String name, String url})>[];

    for (final item in assets.whereType<Map<String, dynamic>>()) {
      final rawName = item['name'] as String? ?? '';
      final name = rawName.toLowerCase();
      final url = item['browser_download_url'] as String?;
      if (url == null) continue;
      assetsByName[name] = (rawName: rawName, url: url);
      if (name.endsWith('.apk')) {
        apkCandidates.add((rawName: rawName, name: name, url: url));
      }
    }

    if (manifest != null) {
      final manifestAssets = manifest['assets'] is Map<String, dynamic> ? manifest['assets'] as Map<String, dynamic> : null;
      final exact = ((manifest['android_asset'] ?? manifestAssets?['androidArm64']) as String?)?.trim().toLowerCase();
      final hit = exact != null && exact.isNotEmpty ? assetsByName[exact] : null;
      if (hit != null) {
        return hit;
      }
    }

    if (apkCandidates.isEmpty) return null;
    bool archOk(String n) => otherArch.isEmpty || !n.contains(otherArch);
    final nonRolling = apkCandidates.where((a) => !a.name.contains('rolling') && archOk(a.name)).toList();
    final pool = nonRolling.isNotEmpty ? nonRolling : apkCandidates.where((a) => archOk(a.name)).toList();
    final picked =
        pool.where((a) => platformTag.isNotEmpty && a.name.contains(platformTag)).firstOrNull ??
        pool.where((a) => arch.isNotEmpty && a.name.contains(arch)).firstOrNull ??
        pool.where((a) => a.name.contains('android')).firstOrNull ??
        pool.firstOrNull;
    return picked == null ? null : (rawName: picked.rawName, url: picked.url);
  }

  static Future<UpdateCheckResult> _parseReleaseJson(Map<String, dynamic> json, String current, String localBuildNumber) async {
    final rawTag = (json['tag_name'] as String? ?? '').trim();
    final rawReleaseName = (json['name'] as String?)?.trim();
    final releaseUrl = json['html_url'] as String? ?? _releasesPageUrl;
    final releaseNotes = json['body'] as String? ?? '';

    String? assetUrl;
    String? assetName;
    String? fallbackUrl;
    String? fallbackName;
    String? sha256SumsUrl;
    String? manifestUrl;
    final sha256Assets = <String, String>{};
    final assetsByName = <String, ({String rawName, String url})>{};
    final assetSizesByName = <String, int>{};
    final assets = json['assets'];
    if (assets is List) {
      final platformTag = detectTargetPlatformTag();
      final arch = platformTag.contains('-') ? platformTag.split('-').last : '';
      final otherArch = arch == 'arm64' ? 'x64' : (arch == 'x64' ? 'arm64' : '');
      for (final item in assets.whereType<Map<String, dynamic>>()) {
        final rawName = item['name'] as String? ?? '';
        final name = rawName.toLowerCase();
        final url = item['browser_download_url'] as String?;
        if (url == null) continue;
        assetsByName[name] = (rawName: rawName, url: url);
        final rawSize = item['size'];
        if (rawSize is int) {
          assetSizesByName[name] = rawSize;
        } else if (rawSize is num) {
          assetSizesByName[name] = rawSize.toInt();
        }
        if (name == 'version.json' || name == 'release-manifest.json') {
          manifestUrl = url;
          continue;
        }
        if (name == 'sha256sums.txt' || name == 'sha256sums') {
          sha256SumsUrl = url;
          continue;
        }
        if (name.endsWith('.sha256') || name.endsWith('.sha256sum')) {
          sha256Assets[name] = url;
          continue;
        }
        if (Platform.isWindows) {
          if (name == 'vesec-setup.exe' || (name.endsWith('.exe') && name.contains('vesec') && name.contains('setup'))) {
            if (assetUrl == null || (!name.contains('rolling') && (assetName?.toLowerCase().contains('rolling') ?? false))) {
              assetUrl = url;
              assetName = rawName;
            }
            continue;
          }
          if (name.endsWith('.zip') && !name.contains('rolling')) {
            if (platformTag.isNotEmpty && name.contains(platformTag)) {
              fallbackUrl = url;
              fallbackName = rawName;
            } else if ((otherArch.isEmpty || !name.contains(otherArch)) && name.contains('windows')) {
              fallbackUrl ??= url;
              fallbackName ??= rawName;
            }
          }
        }
      }
      if (Platform.isAndroid) {
        final picked = matchAndroidApkAsset(assets, platformTag: platformTag);
        if (picked != null) {
          assetUrl = picked.url;
          assetName = picked.rawName;
        }
      }
    }
    assetUrl ??= fallbackUrl;
    assetName ??= fallbackName;

    // Prefer version.json / release-manifest.json for exact version, monotonic versionCode, and asset filenames.
    String? manifestVersion;
    int? manifestVersionCode;
    String? manifestCommit;
    if (manifestUrl != null) {
      final manifest = await _fetchManifestJson(manifestUrl);
      if (manifest != null) {
        final mv = (manifest['version'] as String?)?.trim();
        if (mv != null && mv.isNotEmpty) manifestVersion = mv;
        final vc = manifest['versionCode'];
        if (vc is int) {
          manifestVersionCode = vc;
        } else if (vc is num) {
          manifestVersionCode = vc.toInt();
        } else if (vc is String) {
          manifestVersionCode = int.tryParse(vc.trim());
        }
        final mc = (manifest['commit'] as String?)?.trim();
        if (mc != null && mc.isNotEmpty) manifestCommit = mc.toLowerCase();

        final manifestAssets = manifest['assets'] is Map<String, dynamic> ? manifest['assets'] as Map<String, dynamic> : null;
        if (Platform.isAndroid && assets is List) {
          final hit = matchAndroidApkAsset(assets, platformTag: detectTargetPlatformTag(), manifest: manifest);
          if (hit != null) {
            assetUrl = hit.url;
            assetName = hit.rawName;
          }
        } else if (Platform.isWindows) {
          final exactSetup = ((manifest['windows_setup_asset'] ?? manifestAssets?['windowsInstaller']) as String?)?.trim().toLowerCase();
          final exactZip = ((manifest['windows_zip_asset'] ?? manifestAssets?['windowsX64']) as String?)?.trim().toLowerCase();
          final hit =
              (exactSetup != null && exactSetup.isNotEmpty ? assetsByName[exactSetup] : null) ??
              (exactZip != null && exactZip.isNotEmpty ? assetsByName[exactZip] : null);
          if (hit != null) {
            assetUrl = hit.url;
            assetName = hit.rawName;
          }
        }
      }
    }

    String latest = manifestVersion ?? (rawTag.startsWith('v') ? rawTag.substring(1) : rawTag);
    if (latest.toLowerCase().startsWith('rolling') && rawReleaseName != null) {
      final semMatch = RegExp(r'v?(\d+\.\d+\.\d+)').firstMatch(rawReleaseName);
      if (semMatch != null) {
        latest = semMatch.group(1)!;
      }
    }

    String? sha256AssetUrl = sha256SumsUrl;
    if (sha256AssetUrl == null && assetName != null) {
      final lowerAsset = assetName.toLowerCase();
      sha256AssetUrl = sha256Assets['$lowerAsset.sha256'] ?? sha256Assets['$lowerAsset.sha256sum'];
    }
    if (sha256AssetUrl == null && sha256Assets.length == 1) {
      sha256AssetUrl = sha256Assets.values.first;
    }

    String? expectedSha256;
    if (releaseNotes.isNotEmpty) {
      for (final line in const LineSplitter().convert(releaseNotes)) {
        final lowerLine = line.toLowerCase();
        final matchesAsset = assetName != null && lowerLine.contains(assetName.toLowerCase());
        if (matchesAsset || lowerLine.contains('sha-256') || lowerLine.contains('sha256')) {
          final match = _sha256Regex.firstMatch(line);
          if (match != null) {
            expectedSha256 = match.group(1)!.toLowerCase();
            if (matchesAsset) break;
          }
        }
      }
    }

    String? remoteBuildSha = manifestCommit;
    if (remoteBuildSha == null) {
      final bodyShaMatch = _buildShaRegex.firstMatch(releaseNotes);
      if (bodyShaMatch != null) {
        remoteBuildSha = bodyShaMatch.group(1)!.toLowerCase();
      } else {
        final targetCommitish = (json['target_commitish'] as String? ?? '').trim();
        if (_hexShaRegex.hasMatch(targetCommitish)) {
          remoteBuildSha = targetCommitish.toLowerCase();
        }
      }
    }

    final localVersionCode = int.tryParse(compiledBuildNumber.isNotEmpty ? compiledBuildNumber : localBuildNumber.trim());
    final isRollingTag = rawTag.toLowerCase() == 'rolling-main' || rawTag.toLowerCase().startsWith('rolling');
    final bool hasUpdate;
    if (manifestVersionCode != null && localVersionCode != null && localVersionCode > 0) {
      hasUpdate = manifestVersionCode > localVersionCode;
    } else if (isRollingTag) {
      if (compiledBuildSha.isNotEmpty && remoteBuildSha != null) {
        hasUpdate = !_isSameBuildSha(compiledBuildSha, remoteBuildSha);
      } else {
        hasUpdate = true;
      }
    } else {
      hasUpdate = latest.isNotEmpty && _isNewerVersion(latest, current);
    }

    return UpdateCheckResult(
      status: hasUpdate ? UpdateCheckStatus.updateAvailable : UpdateCheckStatus.upToDate,
      currentVersion: current,
      latestVersion: latest.isEmpty ? current : latest,
      hasUpdate: hasUpdate,
      releaseUrl: releaseUrl,
      assetDownloadUrl: assetUrl,
      assetFileName: assetName,
      expectedSha256: expectedSha256,
      sha256AssetUrl: sha256AssetUrl,
      buildSha: remoteBuildSha,
      releaseName: rawReleaseName,
      releaseNotes: releaseNotes.trim(),
      statusCode: 200,
      latestVersionCode: manifestVersionCode,
      assetSizeBytes: assetName != null ? assetSizesByName[assetName.toLowerCase()] : null,
      tagName: rawTag.isNotEmpty ? rawTag : null,
    );
  }

  static Future<Map<String, dynamic>?> _fetchManifestJson(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final request = await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 8));
      request.headers.set(HttpHeaders.userAgentHeader, 'VeSec');
      final response = await request.close().timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final body = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 8));
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static bool _isSameBuildSha(String a, String b) {
    final la = a.trim().toLowerCase();
    final lb = b.trim().toLowerCase();
    if (la.length < 7 || lb.length < 7) return false;
    return la == lb || la.startsWith(lb) || lb.startsWith(la);
  }

  static Future<UpdateCheckResult> checkLatest() async {
    String current = '';
    String localBuildNumber = '';
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final info = await PackageInfo.fromPlatform();
      current = compiledBuildVersion.isNotEmpty ? compiledBuildVersion : info.version.trim();
      localBuildNumber = info.buildNumber.trim();

      final request = await client.getUrl(Uri.parse(_apiUrl)).timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.userAgentHeader, 'VeSec');
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final response = await request.close().timeout(const Duration(seconds: 10));

      if (response.statusCode == 404) {
        // Fallback: /releases/latest skips prereleases, so scan recent releases for rolling-main or matching platform assets.
        final listRequest = await client.getUrl(Uri.parse(_releasesListUrl)).timeout(const Duration(seconds: 10));
        listRequest.headers.set(HttpHeaders.userAgentHeader, 'VeSec');
        listRequest.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
        final listResponse = await listRequest.close().timeout(const Duration(seconds: 10));
        if (listResponse.statusCode == 403 || listResponse.statusCode == 429) {
          return _errorResult(UpdateCheckStatus.rateLimited, current, statusCode: listResponse.statusCode);
        }
        if (listResponse.statusCode != 200) {
          return _errorResult(UpdateCheckStatus.noReleasePublished, current, statusCode: 404);
        }
        final listBody = await listResponse.transform(utf8.decoder).join().timeout(const Duration(seconds: 10));
        final decodedList = jsonDecode(listBody);
        if (decodedList is List) {
          UpdateCheckResult? fallbackRelease;
          for (final item in decodedList.whereType<Map<String, dynamic>>()) {
            if (item['draft'] == true) continue;
            final parsed = await _parseReleaseJson(item, current, localBuildNumber);
            if (parsed.assetDownloadUrl != null) {
              return parsed;
            }
            fallbackRelease ??= parsed;
          }
          if (fallbackRelease != null) {
            return fallbackRelease;
          }
        }
        return _errorResult(UpdateCheckStatus.noReleasePublished, current, statusCode: 404);
      }
      if (response.statusCode == 403 || response.statusCode == 429) {
        return _errorResult(UpdateCheckStatus.rateLimited, current, statusCode: response.statusCode);
      }
      if (response.statusCode != 200) {
        return _errorResult(UpdateCheckStatus.invalidResponse, current, statusCode: response.statusCode);
      }

      final body = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 10));
      final json = jsonDecode(body) as Map<String, dynamic>;
      return await _parseReleaseJson(json, current, localBuildNumber);
    } on SocketException {
      return _errorResult(UpdateCheckStatus.networkError, current);
    } on TimeoutException {
      return _errorResult(UpdateCheckStatus.networkError, current);
    } on HttpException {
      return _errorResult(UpdateCheckStatus.networkError, current);
    } on FormatException {
      return _errorResult(UpdateCheckStatus.invalidResponse, current);
    } on TypeError {
      return _errorResult(UpdateCheckStatus.invalidResponse, current);
    } catch (_) {
      return _errorResult(UpdateCheckStatus.networkError, current);
    } finally {
      client.close(force: true);
    }
  }

  /// Fetches a `SHA256SUMS.txt` or `.sha256` sidecar file and returns the matching 64-character lowercase hex digest.
  /// When [assetFileName] is provided, matches the line containing that filename.
  static Future<String?> fetchSha256FromAsset(String url, {String? assetFileName}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 10));
      request.headers.set(HttpHeaders.userAgentHeader, 'VeSec');
      final response = await request.close().timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final text = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 10));
      if (assetFileName != null && assetFileName.isNotEmpty) {
        final targetLower = assetFileName.toLowerCase();
        for (final line in const LineSplitter().convert(text)) {
          if (line.toLowerCase().contains(targetLower)) {
            final match = _sha256Regex.firstMatch(line);
            if (match != null) {
              return match.group(1)!.toLowerCase();
            }
          }
        }
        return null;
      }
      final match = _sha256Regex.firstMatch(text);
      return match?.group(1)?.toLowerCase();
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Resolves the deterministic persistent directory for staged update packages.
  static Future<Directory> getUpdateDownloadDir() async {
    Directory base;
    try {
      base = Platform.isAndroid ? await getTemporaryDirectory() : await getApplicationSupportDirectory();
    } catch (_) {
      base = Directory.systemTemp;
    }
    final dir = Directory('${base.path}${Platform.pathSeparator}vesec_updates');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Stable filename key derived from `versionCode`, short `buildSha`, or semantic version.
  static String resolveVersionKey(UpdateCheckResult update) {
    final raw = update.latestVersionCode != null && update.latestVersionCode! > 0
        ? update.latestVersionCode.toString()
        : (update.buildSha != null && update.buildSha!.length >= 7
              ? update.buildSha!.substring(0, 7)
              : (update.latestVersion.isNotEmpty ? update.latestVersion : 'latest'));
    return raw.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
  }

  /// Computes deterministic `finalPath`, `partPath`, and `metaPath` for [update].
  static Future<({String fileName, String finalPath, String partPath, String metaPath, String versionKey})> getUpdatePaths(
    UpdateCheckResult update,
  ) async {
    final key = resolveVersionKey(update);
    final sep = Platform.pathSeparator;
    final isWinExe = Platform.isWindows && (update.assetFileName?.toLowerCase().endsWith('.exe') ?? false);
    if (isWinExe) {
      final dir = Directory.systemTemp;
      const fileName = 'VeSec-Setup.exe';
      final finalPath = '${dir.path}$sep$fileName';
      return (
        fileName: fileName,
        finalPath: finalPath,
        partPath: '$finalPath.part',
        metaPath: '$finalPath.meta.json',
        versionKey: key,
      );
    }
    final dir = await getUpdateDownloadDir();
    final ext = Platform.isWindows ? 'zip' : 'apk';
    final fileName = 'vesec-$key.$ext';
    final finalPath = '${dir.path}$sep$fileName';
    return (
      fileName: fileName,
      finalPath: finalPath,
      partPath: '$finalPath.part',
      metaPath: '$finalPath.meta.json',
      versionKey: key,
    );
  }

  /// Reads saved `.part` progress & `.meta.json` if present for [update].
  static Future<({int receivedBytes, int totalBytes, String? expectedSha256, bool hasPart, bool hasFinal})> readPartialDownloadState(
    UpdateCheckResult update,
  ) async {
    try {
      final paths = await getUpdatePaths(update);
      final finalFile = File(paths.finalPath);
      final hasFinal = await finalFile.exists() && await finalFile.length() > 0;
      final partFile = File(paths.partPath);
      final hasPart = await partFile.exists();
      final received = hasPart ? await partFile.length() : 0;
      var total = 0;
      String? sha;
      final metaFile = File(paths.metaPath);
      if (await metaFile.exists()) {
        final decoded = jsonDecode(await metaFile.readAsString());
        if (decoded is Map<String, dynamic>) {
          final tb = decoded['totalBytes'];
          if (tb is int) total = tb;
          final s = decoded['expectedSha256'];
          if (s is String && s.isNotEmpty) sha = s.toLowerCase();
        }
      }
      return (receivedBytes: received, totalBytes: total, expectedSha256: sha, hasPart: hasPart && received > 0, hasFinal: hasFinal);
    } catch (_) {
      return (receivedBytes: 0, totalBytes: 0, expectedSha256: null, hasPart: false, hasFinal: false);
    }
  }

  /// Deletes stale `.apk` / `.zip` / `.part` / `.meta.json` files belonging to older version keys.
  static Future<void> cleanupSupersededUpdates(String activeVersionKey) async {
    try {
      final dir = await getUpdateDownloadDir();
      final keepPrefix = 'vesec-$activeVersionKey.';
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          final name = entity.uri.pathSegments.last;
          if (name.startsWith('vesec-') && !name.startsWith(keepPrefix)) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }
    } catch (_) {}
  }

  /// Safely promotes a verified `.part` file to its final filename and removes `.meta.json`.
  static Future<String> promotePartFile(String partPath, String finalPath, String metaPath) async {
    final finalFile = File(finalPath);
    if (await finalFile.exists()) {
      await finalFile.delete();
    }
    await File(partPath).rename(finalPath);
    final metaFile = File(metaPath);
    if (await metaFile.exists()) {
      try {
        await metaFile.delete();
      } catch (_) {}
    }
    return finalPath;
  }

  /// Deletes `.part` and `.meta.json` cleanly (used on checksum mismatch or explicit cancel).
  static Future<void> deletePartialFiles(String partPath, String metaPath) async {
    for (final path in [partPath, metaPath]) {
      try {
        final f = File(path);
        if (await f.exists()) {
          await f.delete();
        }
      } catch (_) {}
    }
  }

  static Future<void> _writeDownloadMeta(
    String metaPath, {
    required String url,
    required String versionKey,
    required int totalBytes,
    String? expectedSha256,
  }) async {
    try {
      final payload = {
        'url': url,
        'versionKey': versionKey,
        'totalBytes': totalBytes,
        if (expectedSha256 != null && expectedSha256.isNotEmpty) 'expectedSha256': expectedSha256.toLowerCase(),
        'updatedAtMs': DateTime.now().millisecondsSinceEpoch,
      };
      await File(metaPath).writeAsString(jsonEncode(payload));
    } catch (_) {}
  }

  static int? _parseContentRangeTotal(String? header) {
    if (header == null) return null;
    final slashIdx = header.lastIndexOf('/');
    if (slashIdx == -1 || slashIdx == header.length - 1) return null;
    final totalStr = header.substring(slashIdx + 1).trim();
    return int.tryParse(totalStr);
  }

  /// Downloads [url] into a deterministic `.part` file with HTTP `Range` resumption.
  /// - Preserves `.part` + `.meta.json` on Pause or network drop so the user can resume later.
  /// - Handles `206 Partial Content` (append), `200 OK` (restart safely), and `416 Range Not Satisfiable`.
  /// Returns `(status, partPath, receivedBytes, totalBytes)`.
  static Future<({String status, String? filePath, int receivedBytes, int totalBytes})> downloadUpdateResumable({
    required UpdateCheckResult update,
    required String url,
    String? expectedSha256,
    void Function(double progress)? onProgress,
    void Function(int received, int total)? onBytesProgress,
    bool Function()? isPaused,
    bool Function()? isCancelled,
  }) async {
    final paths = await getUpdatePaths(update);
    await cleanupSupersededUpdates(paths.versionKey);

    final partFile = File(paths.partPath);
    final metaFile = File(paths.metaPath);

    // Discard stale .part if target URL or expected SHA-256 changed for the same versionKey.
    var savedTotal = 0;
    if (await metaFile.exists()) {
      try {
        final decoded = jsonDecode(await metaFile.readAsString());
        if (decoded is Map<String, dynamic>) {
          final savedUrl = decoded['url'] as String? ?? '';
          final savedSha = decoded['expectedSha256'] as String?;
          final tb = decoded['totalBytes'];
          if (tb is int) savedTotal = tb;
          final urlMismatch = savedUrl.isNotEmpty && savedUrl != url;
          final shaMismatch =
              savedSha != null && expectedSha256 != null && expectedSha256.isNotEmpty && savedSha.toLowerCase() != expectedSha256.toLowerCase();
          if (urlMismatch || shaMismatch) {
            await deletePartialFiles(paths.partPath, paths.metaPath);
            savedTotal = 0;
          }
        }
      } catch (_) {}
    }

    var existingLength = await partFile.exists() ? await partFile.length() : 0;
    if (existingLength > 0 && savedTotal > 0 && existingLength == savedTotal) {
      // Already downloaded completely into .part; let caller verify SHA-256 & promote!
      onProgress?.call(1.0);
      onBytesProgress?.call(existingLength, savedTotal);
      return (status: 'completed', filePath: paths.partPath, receivedBytes: existingLength, totalBytes: savedTotal);
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    IOSink? sink;
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'VeSec');
      if (existingLength > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$existingLength-');
      }
      final response = await request.close();

      if (response.statusCode == 416) {
        final rangeTotal = _parseContentRangeTotal(response.headers.value('content-range')) ?? savedTotal;
        if (existingLength > 0 && rangeTotal > 0 && existingLength == rangeTotal) {
          onProgress?.call(1.0);
          onBytesProgress?.call(existingLength, rangeTotal);
          return (status: 'completed', filePath: paths.partPath, receivedBytes: existingLength, totalBytes: rangeTotal);
        }
        // Invalid/oversized .part: reset safely so next attempt starts fresh.
        await deletePartialFiles(paths.partPath, paths.metaPath);
        return (status: 'failed', filePath: null, receivedBytes: 0, totalBytes: 0);
      }

      if (response.statusCode != 200 && response.statusCode != 206) {
        return (status: 'failed', filePath: null, receivedBytes: existingLength, totalBytes: savedTotal);
      }

      final isPartial = response.statusCode == 206 && existingLength > 0;
      var received = isPartial ? existingLength : 0;
      var total = savedTotal;
      if (isPartial) {
        final rangeTotal = _parseContentRangeTotal(response.headers.value('content-range'));
        if (rangeTotal != null && rangeTotal > 0) {
          total = rangeTotal;
        } else if (response.contentLength > 0) {
          total = existingLength + response.contentLength;
        }
      } else {
        // Server ignored Range and returned 200 OK — restart .part cleanly.
        if (await partFile.exists()) {
          await partFile.delete();
        }
        total = response.contentLength > 0 ? response.contentLength : 0;
      }

      await _writeDownloadMeta(
        paths.metaPath,
        url: url,
        versionKey: paths.versionKey,
        totalBytes: total,
        expectedSha256: expectedSha256,
      );

      if (onProgress != null && total > 0) {
        onProgress((received / total).clamp(0.0, 1.0));
      }
      if (onBytesProgress != null) {
        onBytesProgress(received, total);
      }

      final localSink = partFile.openWrite(mode: isPartial ? FileMode.append : FileMode.write);
      sink = localSink;
      var sinkClosed = false;

      try {
        await for (final chunk in response) {
          if (isCancelled != null && isCancelled()) {
            await localSink.close();
            sinkClosed = true;
            await deletePartialFiles(paths.partPath, paths.metaPath);
            return (status: 'cancelled', filePath: null, receivedBytes: 0, totalBytes: total);
          }
          if (isPaused != null && isPaused()) {
            await localSink.flush();
            await localSink.close();
            sinkClosed = true;
            return (status: 'paused', filePath: paths.partPath, receivedBytes: received, totalBytes: total);
          }
          localSink.add(chunk);
          received += chunk.length;
          if (onProgress != null) {
            onProgress(total > 0 ? (received / total).clamp(0.0, 1.0) : -1);
          }
          if (onBytesProgress != null) {
            onBytesProgress(received, total);
          }
        }
        await localSink.flush();
      } finally {
        if (!sinkClosed) {
          await localSink.close();
        }
        sink = null;
      }

      if (received == 0 || (total > 0 && received < total)) {
        // Incomplete due to transient disconnect — keep .part for resumption!
        return (status: 'failed', filePath: paths.partPath, receivedBytes: received, totalBytes: total);
      }
      if (total > 0 && received > total) {
        // Corrupt oversized file — discard.
        await deletePartialFiles(paths.partPath, paths.metaPath);
        return (status: 'failed', filePath: null, receivedBytes: 0, totalBytes: total);
      }
      return (status: 'completed', filePath: paths.partPath, receivedBytes: received, totalBytes: total);
    } catch (_) {
      await sink?.flush();
      await sink?.close();
      final len = await partFile.exists() ? await partFile.length() : existingLength;
      return (status: 'failed', filePath: len > 0 ? paths.partPath : null, receivedBytes: len, totalBytes: savedTotal);
    } finally {
      client.close(force: true);
    }
  }

  /// Streams a file download into [Directory.systemTemp] with optional cancellation.
  /// Reports progress in `[0.0, 1.0]` when Content-Length is known, or `-1` when indeterminate.
  /// Returns `null` on network failure, cancellation, or incomplete download.
  static Future<String?> downloadFile(
    String url, {
    required String fileName,
    Directory? targetDir,
    void Function(double progress)? onProgress,
    void Function(int received, int total)? onBytesProgress,
    bool Function()? isCancelled,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    File? outFile;
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'VeSec');
      final response = await request.close();
      if (response.statusCode != 200) return null;

      final dir = targetDir ?? Directory.systemTemp;
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      outFile = File('${dir.path}/$fileName');
      if (await outFile.exists()) {
        await outFile.delete();
      }
      final sink = outFile.openWrite();
      var sinkClosed = false;

      final total = response.contentLength;
      var received = 0;
      try {
        await for (final chunk in response) {
          if (isCancelled != null && isCancelled()) {
            await sink.close();
            sinkClosed = true;
            if (await outFile.exists()) {
              await outFile.delete();
            }
            return null;
          }
          sink.add(chunk);
          received += chunk.length;
          if (onProgress != null) {
            onProgress(total > 0 ? (received / total).clamp(0.0, 1.0) : -1);
          }
          if (onBytesProgress != null) {
            onBytesProgress(received, total);
          }
        }
        await sink.flush();
      } finally {
        if (!sinkClosed) {
          await sink.close();
        }
      }

      // Reject empty or truncated downloads
      if (received == 0 || (total > 0 && received != total)) {
        if (await outFile.exists()) {
          await outFile.delete();
        }
        return null;
      }
      return outFile.path;
    } catch (_) {
      if (outFile != null && await outFile.exists()) {
        await outFile.delete();
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Streams an APK download into app cache (`getTemporaryDirectory()` -> covered by Android FileProvider cache-path).
  static Future<String?> downloadApk(
    String url, {
    void Function(double progress)? onProgress,
    void Function(int received, int total)? onBytesProgress,
    bool Function()? isCancelled,
  }) async {
    await cleanupDownloadedApks();
    Directory? cacheDir;
    try {
      cacheDir = await getTemporaryDirectory();
    } catch (_) {
      cacheDir = Directory.systemTemp;
    }
    return downloadFile(
      url,
      fileName: 'vesec_update.apk',
      targetDir: cacheDir,
      onProgress: onProgress,
      onBytesProgress: onBytesProgress,
      isCancelled: isCancelled,
    );
  }

  /// Downloads a Windows release ZIP into [Directory.systemTemp].
  static Future<String?> downloadWindowsUpdateZip(
    String url, {
    void Function(double progress)? onProgress,
    void Function(int received, int total)? onBytesProgress,
    bool Function()? isCancelled,
  }) async {
    return downloadFile(
      url,
      fileName: 'vesec_update_win.zip',
      onProgress: onProgress,
      onBytesProgress: onBytesProgress,
      isCancelled: isCancelled,
    );
  }

  /// Locates `vesec-updater.ps1`, stages a copy in temp (so overwriting the install copy is safe),
  /// Resolves the running app version string and numeric build number / versionCode.
  static Future<({String version, int versionCode})> getRunningVersionInfo() async {
    var version = compiledBuildVersion.trim();
    var code = int.tryParse(compiledBuildNumber.trim()) ?? 0;
    try {
      final info = await PackageInfo.fromPlatform();
      if (version.isEmpty) version = info.version.trim();
      if (code <= 0) code = int.tryParse(info.buildNumber.trim()) ?? 0;
    } catch (_) {}
    return (version: version, versionCode: code);
  }

  static String getWindowsUpdateLogPath() {
    final localAppData = Platform.environment['LOCALAPPDATA'];
    if (localAppData != null && localAppData.isNotEmpty) {
      return '$localAppData\\VeSec\\update.log';
    }
    return '${Directory.systemTemp.path}\\vesec-update.log';
  }

  static Future<void> _appendLauncherLog(String message) async {
    try {
      final logFile = File(getWindowsUpdateLogPath());
      if (!await logFile.parent.exists()) {
        await logFile.parent.create(recursive: true);
      }
      final ts = DateTime.now().toIso8601String();
      await logFile.writeAsString('[$ts] [LAUNCHER] $message\n', mode: FileMode.append);
    } catch (_) {}
  }

  static Future<bool> _needsWindowsElevation(String installDir) async {
    final lower = installDir.toLowerCase();
    if (lower.contains(r'\program files\') ||
        lower.endsWith(r'\program files') ||
        lower.contains(r'\program files (x86)\') ||
        lower.endsWith(r'\program files (x86)')) {
      return true;
    }
    final probe = File('$installDir\\.vesec_write_test_${DateTime.now().millisecondsSinceEpoch}');
    try {
      await probe.writeAsString('ok', flush: true);
      if (await probe.exists()) {
        await probe.delete();
      }
      return false;
    } catch (_) {
      return true;
    }
  }

  /// Launches `vesec-updater.ps1` detached from a unique temp copy so in-place extraction can
  /// safely replace `InstallDir\vesec-updater.ps1`. The script itself handles UAC self-elevation
  /// when `installDir` is inside `Program Files` / `Program Files (x86)`.
  static Future<({bool ok, bool elevated, String? error})> launchWindowsUpdater(
    String zipPath, {
    String? expectedSha256,
    String? oldVersion,
    int? oldVersionCode,
    String? targetVersion,
    int? targetVersionCode,
  }) async {
    if (!Platform.isWindows) {
      return (ok: false, elevated: false, error: 'Unsupported platform');
    }
    try {
      // Primary path: Inno Setup per-user installer (VeSec-Setup.exe) — zero UAC prompts.
      if (zipPath.toLowerCase().endsWith('.exe')) {
        if (!await File(zipPath).exists()) {
          final msg = 'Installer not found: $zipPath';
          await _appendLauncherLog(msg);
          return (ok: false, elevated: false, error: msg);
        }
        await _appendLauncherLog('Launching Inno Setup installer silently: $zipPath');
        await Process.start(
          zipPath,
          ['/SILENT', '/CLOSEAPPLICATIONS', '/RESTARTAPPLICATIONS', '/NOCANCEL'],
          mode: ProcessStartMode.detached,
        );
        return (ok: true, elevated: false, error: null);
      }

      final installDir = File(Platform.resolvedExecutable).parent.path;
      final batPath = '$installDir\\Update-VeSec.bat';
      if (await File(batPath).exists()) {
        await _appendLauncherLog('Launching Update-VeSec.bat detached: $batPath');
        await Process.start('cmd.exe', ['/c', batPath], mode: ProcessStartMode.detached);
        return (ok: true, elevated: true, error: null);
      }

      final candidates = [
        '$installDir\\vesec-updater.ps1',
        '${Directory.current.path}\\support\\scripts\\vesec-updater.ps1',
      ];
      String? scriptPath;
      for (final c in candidates) {
        if (await File(c).exists()) {
          scriptPath = c;
          break;
        }
      }
      if (scriptPath == null) {
        final msg = 'vesec-updater.ps1 not found (checked: ${candidates.join(', ')})';
        await _appendLauncherLog(msg);
        return (ok: false, elevated: false, error: msg);
      }

      // Run from a unique temp copy so in-place extraction can safely replace InstallDir\vesec-updater.ps1
      // and avoid colliding with a locked previous temp script.
      final stagedScript = '${Directory.systemTemp.path}\\vesec-updater-run-${DateTime.now().millisecondsSinceEpoch}.ps1';
      await File(scriptPath).copy(stagedScript);

      final updaterArgs = <String>[
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-File',
        stagedScript,
        '-InstallDir',
        installDir,
        '-ParentPid',
        pid.toString(),
        if (zipPath.trim().isNotEmpty) ...['-ZipPath', zipPath],
        if (expectedSha256 != null && expectedSha256.trim().isNotEmpty) ...[
          '-ExpectedSha256',
          expectedSha256.trim().toLowerCase(),
        ],
        if (oldVersion != null && oldVersion.isNotEmpty) ...['-OldVersion', oldVersion],
        if (oldVersionCode != null && oldVersionCode > 0) ...['-OldVersionCode', oldVersionCode.toString()],
        if (targetVersion != null && targetVersion.isNotEmpty) ...['-TargetVersion', targetVersion],
        if (targetVersionCode != null && targetVersionCode > 0) ...['-TargetVersionCode', targetVersionCode.toString()],
        '-Relaunch',
        '-NoWipeUserData',
      ];

      final needsElevation = await _needsWindowsElevation(installDir);
      await _appendLauncherLog(
        needsElevation
            ? 'Launching updater script (self-elevation expected for protected dir): $stagedScript'
            : 'Launching updater script: $stagedScript',
      );
      await Process.start(
        'powershell.exe',
        updaterArgs,
        mode: ProcessStartMode.detached,
      );
      return (ok: true, elevated: needsElevation, error: null);
    } catch (e) {
      final msg = 'Failed to launch Windows updater: $e';
      await _appendLauncherLog(msg);
      return (ok: false, elevated: false, error: msg);
    }
  }

  /// Verifies APK integrity before launching the system installer.
  /// - If [expectedSha256] is provided, requires an exact SHA-256 match.
  /// - Otherwise falls back to verifying non-trivial file size and valid ZIP/APK archive markers.
  static Future<bool> verifyApkIntegrity(String filePath, {String? expectedSha256}) async {
    if (expectedSha256 != null && expectedSha256.trim().isNotEmpty) {
      return verifyFileSha256(filePath, expectedSha256);
    }
    RandomAccessFile? raf;
    try {
      final file = File(filePath);
      if (!await file.exists()) return false;
      final length = await file.length();
      // APKs must be non-trivial in size (minimum 100 KB sanity guard)
      if (length < 100 * 1024) return false;

      raf = await file.open();
      final header = await raf.read(4);
      // Standard ZIP/APK local file header magic: PK\x03\x04
      if (header.length < 4 || header[0] != 0x50 || header[1] != 0x4B || header[2] != 0x03 || header[3] != 0x04) {
        return false;
      }

      // Check End of Central Directory (PK\x05\x06) within the trailing 64 KB
      final tailSize = length > 65557 ? 65557 : length;
      await raf.setPosition(length - tailSize);
      final tail = await raf.read(tailSize);
      for (var i = tail.length - 4; i >= 0; i--) {
        if (tail[i] == 0x50 && tail[i + 1] == 0x4B && tail[i + 2] == 0x05 && tail[i + 3] == 0x06) {
          return true;
        }
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      await raf?.close();
    }
  }

  /// Computes SHA-256 of [filePath] in streaming mode and compares it against [expectedHex].
  static Future<bool> verifyFileSha256(String filePath, String expectedHex) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return false;
      final digest = await sha256.bind(file.openRead()).first;
      return digest.toString().toLowerCase() == expectedHex.trim().toLowerCase();
    } catch (_) {
      return false;
    }
  }

  /// Deletes any staged `vesec_update*.apk` files from the app temp/cache directory.
  static Future<void> cleanupDownloadedApks() async {
    try {
      final tempDir = Directory.systemTemp;
      if (!await tempDir.exists()) return;
      await for (final entity in tempDir.list(followLinks: false)) {
        if (entity is File) {
          final base = entity.uri.pathSegments.last.toLowerCase();
          if (base.startsWith('vesec_update') && base.endsWith('.apk')) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }
    } catch (_) {}
  }

  static bool _isNewerVersion(String latest, String current) {
    List<int> parse(String v) => v.split('+').first.split('.').map((s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
    final l = parse(latest);
    final c = parse(current);
    final maxLen = l.length > c.length ? l.length : c.length;
    for (var i = 0; i < maxLen; i++) {
      final lv = i < l.length ? l[i] : 0;
      final cv = i < c.length ? c[i] : 0;
      if (lv > cv) return true;
      if (lv < cv) return false;
    }
    return false;
  }
}
