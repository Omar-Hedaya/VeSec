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
      request.headers.set(HttpHeaders.userAgentHeader, 'LocalSend-Mod');
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final response = await request.close();
      if (response.statusCode != 200) return null;

      final body = await response.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final rawTag = (json['tag_name'] as String? ?? '').trim();
      final latest = rawTag.startsWith('v') ? rawTag.substring(1) : rawTag;
      final releaseUrl = json['html_url'] as String? ?? 'https://github.com/Omar-Hedaya/localsend/releases';

      String? assetUrl;
      final assets = json['assets'];
      if (assets is List) {
        final targetExt = Platform.isAndroid ? '.apk' : (Platform.isWindows ? '.exe' : '');
        for (final item in assets.whereType<Map<String, dynamic>>()) {
          final name = (item['name'] as String? ?? '').toLowerCase();
          final url = item['browser_download_url'] as String?;
          if (url != null && targetExt.isNotEmpty && name.endsWith(targetExt)) {
            assetUrl = url;
            break;
          }
          if (url != null && Platform.isWindows && name.endsWith('.zip')) {
            assetUrl ??= url;
          }
        }
      }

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
