import 'dart:convert';
import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';

class UpdateCheckResult {
  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final String releaseUrl;
  final String? assetDownloadUrl;

  const UpdateCheckResult({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    required this.releaseUrl,
    this.assetDownloadUrl,
  });
}

/// Checks GitHub Releases API for newer versions of Omar-Hedaya/localsend.
class UpdateCheckerHelper {
  UpdateCheckerHelper._();

  static const _apiUrl = 'https://api.github.com/repos/Omar-Hedaya/localsend/releases/latest';

  static Future<UpdateCheckResult?> checkLatest() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final info = await PackageInfo.fromPlatform();
      final current = info.version.trim();

      final request = await client.getUrl(Uri.parse(_apiUrl));
      request.headers.set(HttpHeaders.userAgentHeader, 'VeSec');
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final response = await request.close();
      if (response.statusCode != 200) return null;

      final body = await response.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final rawTag = (json['tag_name'] as String? ?? '').trim();
      final latest = rawTag.startsWith('v') ? rawTag.substring(1) : rawTag;
      final releaseUrl = json['html_url'] as String? ?? 'https://github.com/Omar-Hedaya/localsend/releases';

      String? assetUrl;
      String? fallbackUrl;
      final assets = json['assets'];
      if (assets is List) {
        final targetExt = Platform.isAndroid ? '.apk' : (Platform.isWindows ? '.zip' : '');
        for (final item in assets.whereType<Map<String, dynamic>>()) {
          final name = (item['name'] as String? ?? '').toLowerCase();
          final url = item['browser_download_url'] as String?;
          if (url == null) continue;
          if (Platform.isAndroid && name.endsWith('.apk')) {
            if (name.contains('vesec') || name.contains('arm64')) {
              assetUrl = url;
              break;
            }
            fallbackUrl ??= url;
          } else if (Platform.isWindows) {
            if (name.endsWith('.zip') && (name.contains('vesec') || name.contains('windows'))) {
              assetUrl = url;
              break;
            }
            if (name.endsWith('.exe') || name.endsWith('.zip')) {
              fallbackUrl ??= url;
            }
          } else if (targetExt.isNotEmpty && name.endsWith(targetExt)) {
            fallbackUrl ??= url;
          }
        }
      }
      assetUrl ??= fallbackUrl;

      final hasUpdate = latest.isNotEmpty && _isNewerVersion(latest, current);
      return UpdateCheckResult(
        currentVersion: current,
        latestVersion: latest.isEmpty ? current : latest,
        hasUpdate: hasUpdate,
        releaseUrl: releaseUrl,
        assetDownloadUrl: assetUrl,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Streams an APK download into [Directory.systemTemp] (covered by Android FileProvider cache-path).
  /// Reports progress in `[0.0, 1.0]` when Content-Length is known, or `-1` when indeterminate.
  static Future<String?> downloadApk(
    String url, {
    void Function(double progress)? onProgress,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    IOSink? sink;
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'VeSec');
      final response = await request.close();
      if (response.statusCode != 200) return null;

      final outFile = File('${Directory.systemTemp.path}/vesec_update.apk');
      if (await outFile.exists()) {
        await outFile.delete();
      }
      sink = outFile.openWrite();

      final total = response.contentLength;
      var received = 0;
      await for (final chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        if (onProgress != null) {
          onProgress(total > 0 ? (received / total).clamp(0.0, 1.0) : -1);
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      return outFile.path;
    } catch (_) {
      return null;
    } finally {
      await sink?.close();
      client.close(force: true);
    }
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
