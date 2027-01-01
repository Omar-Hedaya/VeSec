import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:system_settings_2/system_settings_2.dart';

/// Guided offline Hotspot dialog with Wi-Fi QR Code generator and quick shortcut
/// to open system hotspot/tethering settings.
class HotspotQrDialog extends StatefulWidget {
  final PersistenceService persistence;

  const HotspotQrDialog({required this.persistence, super.key});

  static Future<void> open(BuildContext context, PersistenceService persistence) async {
    await showDialog<void>(
      context: context,
      builder: (_) => HotspotQrDialog(persistence: persistence),
    );
  }

  /// Generates standard WPA Wi-Fi QR payload (`WIFI:T:WPA;S:...;P:...;;`).
  static String buildWifiQrPayload(String ssid, String password) {
    final safeSsid = ssid.replaceAll(';', r'\;').replaceAll(':', r'\:');
    final safePass = password.replaceAll(';', r'\;').replaceAll(':', r'\:');
    final authType = safePass.isEmpty ? 'nopass' : 'WPA';
    return 'WIFI:T:$authType;S:$safeSsid;P:$safePass;;';
  }

  @override
  State<HotspotQrDialog> createState() => _HotspotQrDialogState();
}

class _HotspotQrDialogState extends State<HotspotQrDialog> {
  late final _ssidController = TextEditingController(text: widget.persistence.getHotspotSsid());
  late final _passController = TextEditingController(text: widget.persistence.getHotspotPassword());

  @override
  void dispose() {
    _ssidController.dispose();
    _passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ssid = _ssidController.text.trim();
    final pass = _passController.text;
    final qrPayload = ssid.isEmpty ? null : HotspotQrDialog.buildWifiQrPayload(ssid, pass);

    return AlertDialog(
      title: Text(ModStrings.hotspotQrTitle),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'أنشئ نقطة اتصال محلية لنقل الملفات بدون إنترنت أو راوتر.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _ssidController,
                onChanged: (v) {
                  // ignore: discarded_futures
                  widget.persistence.setHotspotSsid(v);
                  setState(() {});
                },
                decoration: InputDecoration(
                  labelText: ModStrings.hotspotSsidLabel,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _passController,
                onChanged: (v) {
                  // ignore: discarded_futures
                  widget.persistence.setHotspotPassword(v);
                  setState(() {});
                },
                decoration: InputDecoration(
                  labelText: ModStrings.hotspotPasswordLabel,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              if (qrPayload != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SizedBox(
                    width: 180,
                    height: 180,
                    child: PrettyQrView.data(data: qrPayload),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  ModStrings.hotspotScanHint,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              if (Platform.isAndroid) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await SystemSettings.wireless();
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.wifi_tethering, size: 18),
                  label: Text(ModStrings.openHotspotSettings),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
