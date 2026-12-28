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
  });

  /// Returns a clear user-facing identifier for the new release (e.g. `v1.20.0` or `rolling-main (abc1234)`).
  String get displayVersionLabel {
    final shortSha = (buildSha != null && buildSha!.length >= 7) ? buildSha!.substring(0, 7) : buildSha;
    if (latestVersion.toLowerCase().startsWith('rolling')) {
      return shortSha != null && shortSha.isNotEmpty ? '$latestVersion ($shortSha)' : latestVersion;
    }
    if (latestVersion.isNotEmpty) {
      return 'v$latestVersion';
    }
    if (releaseName != null && releaseName!.trim().isNotEmpty) {
      return releaseName!.trim();
    }
    return shortSha != null && shortSha.isNotEmpty ? shortSha : 'latest';
  }
}

/// Checks GitHub Releases API for newer versions of Omar-Hedaya/localsend.
class UpdateCheckerHelper {
  UpdateCheckerHelper._();

  static const compiledBuildSha = String.fromEnvironment('VESEC_BUILD_SHA');
  static const compiledBuildNumber = String.fromEnvironment('VESEC_BUILD_NUMBER');
  static const _apiUrl = 'https://api.github.com/repos/Omar-Hedaya/localsend/releases/latest';
  static const _releasesListUrl = 'https://api.github.com/repos/Omar-Hedaya/localsend/releases?per_page=10';
  static const _releasesPageUrl = 'https://github.com/Omar-Hedaya/localsend/releases';
  static final _sha256Regex = RegExp(r'\b([a-fA-F0-9]{64})\b');
  static final _buildShaRegex = RegExp(r'build[\s_-]*sha\s*[:=]\s*([a-fA-F0-9]{7,40})', caseSensitive: false);
  static final _hexShaRegex = RegExp(r'^[a-fA-F0-9]{7,40}$');

  /// Formats the installed app version alongside dynamic build number and short Build SHA (e.g. `1.19.2 (#12 • abc1234)`).
  static String formatVersionDisplay(String version, String packageBuildNumber) {
    final buildNum = compiledBuildNumber.isNotEmpty ? compiledBuildNumber : packageBuildNumber.trim();
    final rawSha = compiledBuildSha.trim();
    final shortSha = rawSha.length >= 7 ? rawSha.substring(0, 7) : rawSha;
    final parts = <String>[
      if (buildNum.isNotEmpty) '#$buildNum',
      if (shortSha.isNotEmpty) shortSha,
    ];
    return parts.isEmpty ? version : '$version (${parts.join(' • ')})';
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

  static UpdateCheckResult _parseReleaseJson(Map<String, dynamic> json, String current) {
    final rawTag = (json['tag_name'] as String? ?? '').trim();
    final latest = rawTag.startsWith('v') ? rawTag.substring(1) : rawTag;
    final releaseUrl = json['html_url'] as String? ?? _releasesPageUrl;
    final releaseNotes = json['body'] as String? ?? '';

    String? assetUrl;
    String? assetName;
    String? fallbackUrl;
    String? fallbackName;
    String? sha256SumsUrl;
    final sha256Assets = <String, String>{};
    final assets = json['assets'];
    if (assets is List) {
      final platformTag = detectTargetPlatformTag();
      final targetExt = Platform.isAndroid ? '.apk' : (Platform.isWindows ? '.zip' : '');
      final otherArch = platformTag.endsWith('-arm64') ? 'x64' : (platformTag.endsWith('-x64') ? 'arm64' : '');
      for (final item in assets.whereType<Map<String, dynamic>>()) {
        final rawName = item['name'] as String? ?? '';
        final name = rawName.toLowerCase();
        final url = item['browser_download_url'] as String?;
        if (url == null) continue;
        if (name == 'sha256sums.txt' || name == 'sha256sums') {
          sha256SumsUrl = url;
          continue;
        }
        if (name.endsWith('.sha256') || name.endsWith('.sha256sum')) {
          sha256Assets[name] = url;
          continue;
        }
        if (targetExt.isNotEmpty && name.endsWith(targetExt)) {
          if (platformTag.isNotEmpty && name.contains(platformTag)) {
            assetUrl = url;
            assetName = rawName;
          } else if (Platform.isAndroid && (otherArch.isEmpty || !name.contains(otherArch)) && name.contains('android')) {
            fallbackUrl ??= url;
            fallbackName ??= rawName;
          } else if (Platform.isWindows && (otherArch.isEmpty || !name.contains(otherArch)) && name.contains('windows')) {
            fallbackUrl ??= url;
            fallbackName ??= rawName;
          }
        }
      }
    }
    assetUrl ??= fallbackUrl;
    assetName ??= fallbackName;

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

    String? remoteBuildSha;
    final bodyShaMatch = _buildShaRegex.firstMatch(releaseNotes);
    if (bodyShaMatch != null) {
      remoteBuildSha = bodyShaMatch.group(1)!.toLowerCase();
    } else {
      final targetCommitish = (json['target_commitish'] as String? ?? '').trim();
      if (_hexShaRegex.hasMatch(targetCommitish)) {
        remoteBuildSha = targetCommitish.toLowerCase();
      }
    }

    final isRollingTag = rawTag.toLowerCase() == 'rolling-main' || latest.toLowerCase().startsWith('rolling');
    final bool hasUpdate;
    if (isRollingTag) {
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
      releaseName: (json['name'] as String?)?.trim(),
      releaseNotes: releaseNotes.trim(),
      statusCode: 200,
    );
  }

  static bool _isSameBuildSha(String a, String b) {
    final la = a.trim().toLowerCase();
    final lb = b.trim().toLowerCase();
    if (la.length < 7 || lb.length < 7) return false;
    return la == lb || la.startsWith(lb) || lb.startsWith(la);
  }

  static Future<UpdateCheckResult> checkLatest() async {
    String current = '';
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final info = await PackageInfo.fromPlatform();
      current = info.version.trim();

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
            final parsed = _parseReleaseJson(item, current);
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
      return _parseReleaseJson(json, current);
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
  /// and launches it detached with `-ZipPath`, `-InstallDir`, `-ParentPid`, `-Relaunch`, and `-NoWipeUserData`.
  static Future<bool> launchWindowsUpdater(String zipPath, {String? expectedSha256}) async {
    if (!Platform.isWindows) return false;
    try {
      final installDir = File(Platform.resolvedExecutable).parent.path;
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
      if (scriptPath == null) return false;

      // Run from a temp copy so in-place extraction can safely replace InstallDir\vesec-updater.ps1.
      final stagedScript = '${Directory.systemTemp.path}\\vesec-updater-run.ps1';
      await File(scriptPath).copy(stagedScript);

      final args = <String>[
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-File',
        stagedScript,
        '-ZipPath',
        zipPath,
        '-InstallDir',
        installDir,
        '-ParentPid',
        pid.toString(),
        if (expectedSha256 != null && expectedSha256.trim().isNotEmpty) ...[
          '-ExpectedSha256',
          expectedSha256.trim().toLowerCase(),
        ],
        '-Relaunch',
        '-NoWipeUserData',
      ];

      await Process.start(
        'powershell.exe',
        args,
        mode: ProcessStartMode.detached,
      );
      return true;
    } catch (_) {
      return false;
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
