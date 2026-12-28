import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/favorite_device.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

/// Displays a QR code encoding saved Favorite devices (`alias`, `ip`, `port`, `fingerprint`).
class FavoritesQrDialog extends StatelessWidget {
  final List<FavoriteDevice> favorites;

  const FavoritesQrDialog({required this.favorites, super.key});

  static Future<void> open(BuildContext context, List<FavoriteDevice> favorites) async {
    await showDialog<void>(
      context: context,
      builder: (_) => FavoritesQrDialog(favorites: favorites),
    );
  }

  @override
  Widget build(BuildContext context) {
    final payload = jsonEncode(
      favorites
          .map(
            (f) => {
              'a': f.alias,
              'ip': f.ip,
              'p': f.port,
              'fp': f.fingerprint,
            },
          )
          .toList(),
    );

    return AlertDialog(
      title: Text(ModStrings.favoritesQrTitle),
      content: favorites.isEmpty
          ? Text(ModStrings.noChatDevices, style: const TextStyle(color: Colors.grey))
          : Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: SizedBox(
                width: 220,
                height: 220,
                child: PrettyQrView.data(data: payload),
              ),
            ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
