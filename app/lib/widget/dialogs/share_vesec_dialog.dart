import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

/// Shareable VeSec card with QR code pointing to the GitHub Releases page.
class ShareVesecDialog extends StatelessWidget {
  const ShareVesecDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(context: context, builder: (_) => const ShareVesecDialog());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.black,
      title: Text('${ModStrings.vesecBrand} — ${ModStrings.vesecSubtitle}', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: SizedBox(
              width: 210,
              height: 210,
              child: PrettyQrView.data(data: ModStrings.vesecReleasesUrl),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            ModStrings.shareVesecHint,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
