import 'dart:io';

import 'package:localsend_app/util/target_folder_check_helper.dart';

class DiagnosticItem {
  final String label;
  final bool passed;
  final String detail;

  const DiagnosticItem({required this.label, required this.passed, required this.detail});
}

/// Runs lightweight one-tap diagnostics: local IPv4, port availability, and save folder writability.
class NetworkTroubleshooterHelper {
  NetworkTroubleshooterHelper._();

  static Future<List<DiagnosticItem>> runChecks({
    required int port,
    required String? destinationPath,
  }) async {
    final results = <DiagnosticItem>[];

    // 1. Local IPv4 interface check
    try {
      final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
      final ips = interfaces.expand((i) => i.addresses.map((a) => a.address)).toList();
      results.add(
        DiagnosticItem(
          label: 'Local IPv4',
          passed: ips.isNotEmpty,
          detail: ips.isEmpty ? 'No LAN IPv4 detected' : ips.join(', '),
        ),
      );
    } catch (e) {
      results.add(DiagnosticItem(label: 'Local IPv4', passed: false, detail: '$e'));
    }

    // 2. Port check (loopback bind test on alternate or connect check)
    try {
      final socket = await Socket.connect('127.0.0.1', port, timeout: const Duration(milliseconds: 600));
      socket.destroy();
      results.add(DiagnosticItem(label: 'Server Port ($port)', passed: true, detail: 'Listening on localhost:$port'));
    } catch (_) {
      results.add(DiagnosticItem(label: 'Server Port ($port)', passed: false, detail: 'Port $port not currently reachable'));
    }

    // 3. Destination folder writability check
    if (destinationPath != null && destinationPath.isNotEmpty) {
      final writable = await TargetFolderCheckHelper.isWritable(destinationPath);
      results.add(
        DiagnosticItem(
          label: 'Save Folder',
          passed: writable,
          detail: writable ? destinationPath : 'Not writable: $destinationPath',
        ),
      );
    } else {
      results.add(const DiagnosticItem(label: 'Save Folder', passed: true, detail: 'Using system default'));
    }

    return results;
  }
}
