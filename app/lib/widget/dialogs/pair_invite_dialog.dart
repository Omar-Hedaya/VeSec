import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/favorite_device.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/local_ip_provider.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/provider/security_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Offline peer pairing dialog using `vesec://pair?name=...&ip=...&port=...&fp=...`
/// deep links and scannable QR codes (no accounts or backend required).
/// Keeps a clean seam for optional relay-based remote pairing in the future.
class PairInviteDialog extends StatefulWidget {
  const PairInviteDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const PairInviteDialog(),
    );
  }

  /// Builds a shareable offline invite URI for the current device.
  static String buildInviteUri({
    required String alias,
    required String ip,
    required int port,
    required String fingerprint,
  }) {
    return Uri(
      scheme: 'vesec',
      host: 'pair',
      queryParameters: {
        'name': alias,
        'ip': ip,
        'port': port.toString(),
        if (fingerprint.isNotEmpty) 'fp': fingerprint,
      },
    ).toString();
  }

  /// Parses either a `vesec://pair?...` invite link or a raw `IP:Port` string.
  static ({String alias, String ip, int port, String fingerprint})? parseInvite(String raw, {String? fallbackAlias}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.toLowerCase().startsWith('vesec://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null || uri.host.toLowerCase() != 'pair') return null;
      final ip = uri.queryParameters['ip']?.trim() ?? '';
      final port = int.tryParse(uri.queryParameters['port']?.trim() ?? '') ?? 53317;
      if (ip.isEmpty || port <= 0 || port > 65535) return null;
      final name = uri.queryParameters['name']?.trim() ?? '';
      final fp = uri.queryParameters['fp']?.trim() ?? '';
      return (
        alias: name.isNotEmpty ? name : (fallbackAlias?.trim().isNotEmpty == true ? fallbackAlias!.trim() : ip),
        ip: ip,
        port: port,
        fingerprint: fp.isNotEmpty ? fp : 'manual-$ip:$port',
      );
    }

    // Raw IP:Port fallback (e.g. 192.168.1.42:53317 or 192.168.1.42)
    final parts = trimmed.split(':');
    final ip = parts.first.trim();
    if (ip.isEmpty || !ip.contains('.')) return null;
    final port = parts.length > 1 ? (int.tryParse(parts.last.trim()) ?? 53317) : 53317;
    if (port <= 0 || port > 65535) return null;
    return (
      alias: fallbackAlias?.trim().isNotEmpty == true ? fallbackAlias!.trim() : ip,
      ip: ip,
      port: port,
      fingerprint: 'manual-$ip:$port',
    );
  }

  @override
  State<PairInviteDialog> createState() => _PairInviteDialogState();
}

class _PairInviteDialogState extends State<PairInviteDialog> with Refena, SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _inputController = TextEditingController();
  final _aliasController = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _inputController.dispose();
    _aliasController.dispose();
    super.dispose();
  }

  Future<void> _addPeer() async {
    final parsed = PairInviteDialog.parseInvite(_inputController.text, fallbackAlias: _aliasController.text);
    if (parsed == null) {
      setState(() => _error = ModStrings.inviteInvalidInput);
      return;
    }

    await ref
        .redux(favoritesProvider)
        .dispatchAsync(
          AddFavoriteAction(
            FavoriteDevice.fromValues(
              fingerprint: parsed.fingerprint,
              ip: parsed.ip,
              port: parsed.port,
              alias: parsed.alias,
            ),
          ),
        );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.inviteAddedSuccess)));
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final serverState = context.watch(serverProvider);
    final localIps = context.watch(localIpProvider).localIps;
    final settings = context.watch(settingsProvider);
    final alias = serverState?.alias ?? settings.alias;
    final port = serverState?.port ?? settings.port;
    final ip = localIps.isNotEmpty ? localIps.first : '127.0.0.1';
    final fingerprint = ref.read(securityProvider.select((s) => s.certificateHash));
    final inviteUri = PairInviteDialog.buildInviteUri(
      alias: alias,
      ip: ip,
      port: port,
      fingerprint: fingerprint,
    );

    return AlertDialog(
      title: Text(ModStrings.addPeerInvite),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TabBar(
              controller: _tabController,
              tabs: [
                Tab(text: ModStrings.myInviteTab),
                Tab(text: ModStrings.joinPeerTab),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 270,
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: My Invite QR & Link
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: SizedBox(
                          width: 150,
                          height: 150,
                          child: PrettyQrView.data(data: inviteUri),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '$alias • $ip:$port',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: inviteUri));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.inviteLinkCopied)));
                          }
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: Text(ModStrings.copyInviteLink),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ModStrings.inviteOfflineNote,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey, fontSize: 11),
                      ),
                    ],
                  ),
                  // Tab 2: Add Peer by Invite Link or IP:Port
                  SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _inputController,
                          maxLines: 2,
                          textDirection: TextDirection.ltr,
                          onChanged: (_) {
                            if (_error != null) setState(() => _error = null);
                          },
                          decoration: InputDecoration(
                            labelText: ModStrings.pasteInviteHint,
                            errorText: _error,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _aliasController,
                          decoration: InputDecoration(
                            labelText: ModStrings.inviteAliasHint,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _addPeer,
                          icon: const Icon(Icons.person_add_outlined, size: 18),
                          label: Text(ModStrings.joinPeerTab),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          ModStrings.inviteOfflineNote,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
