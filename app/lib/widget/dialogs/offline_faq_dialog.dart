import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Built-in bilingual (English / Arabic) offline FAQ & guide dialog.
class OfflineFaqDialog extends StatelessWidget {
  const OfflineFaqDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(context: context, builder: (_) => const OfflineFaqDialog());
  }

  @override
  Widget build(BuildContext context) {
    final isAr = LocaleSettings.currentLocale == AppLocale.ar;
    final items = isAr
        ? const [
            ('اختصارات لوحة المفاتيح (Windows)', 'Ctrl+1/2/3/4 للتنقل بين التبويبات • Ctrl+K للوحة الأوامر • Ctrl+F للسجل • Ctrl+V لإرسال الحافظة.'),
            ('حل مشاكل اكتشاف الأجهزة', 'تأكد أن الجهازين على نفس شبكة Wi-Fi، وأوقف أي VPN نشط، واسمح للتطبيق عبر جدار حماية Windows (منفذ 53317).'),
            ('الإرسال بدون راوتر', 'اضغط "إنشاء شبكة محلية" في تبويب الإرسال لتوليد رمز Wi-Fi QR والاتصال مباشرة.'),
            ('الملفات الشخصية السريعة', 'اختر المنزل / الجامعة / العمل لتبديل وضع التخفي والإعدادات تلقائياً.'),
          ]
        : const [
            ('Keyboard Shortcuts (Windows)', 'Ctrl+1/2/3/4 switch tabs • Ctrl+K command palette • Ctrl+F history • Ctrl+V paste clipboard.'),
            ('Discovery Troubleshooting', 'Ensure both devices share the same Wi-Fi, disable active VPNs, and allow port 53317 in Windows Firewall.'),
            ('Offline Hotspot Transfers', 'Use "Create local network" on the Send tab to generate a Wi-Fi QR code without a router.'),
            ('Quick Profiles', 'Switch between Home / University / Work profiles to toggle incognito mode and defaults together.'),
          ];

    return AlertDialog(
      title: Text(ModStrings.offlineFaqTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: items
                .map(
                  (it) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(it.$1, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(it.$2, style: const TextStyle(fontSize: 12.5)),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.general.close)),
      ],
    );
  }
}
