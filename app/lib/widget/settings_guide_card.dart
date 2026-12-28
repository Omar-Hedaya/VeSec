import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/bidi_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Collapsible deep-explanation guide card for VeSec settings (collapsed by default).
/// Grouped into 5 sections covering what each ambiguous setting does, when to enable it,
/// and any side effects or caveats.
class SettingsGuideCard extends StatelessWidget {
  const SettingsGuideCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isAr = LocaleSettings.currentLocale == AppLocale.ar;
    final colors = Theme.of(context).colorScheme;

    final sections = <({IconData icon, String title, List<(String, String)> items})>[
      (
        icon: Icons.tune,
        title: ModStrings.guideSecGeneral,
        items: isAr
            ? const [
                ('AMOLED Black (#000000)', 'يطفئ بكسلات شاشة OLED لتوفير البطارية وإعطاء تباين عالٍ. لا يؤثر على الأجهزة ذات شاشات LCD.'),
                (
                  'Global UI Scale',
                  'يكبّر أو يصغّر حجم الخطوط والعناصر (85%–130%). مفيد للأجهزة اللوحية أو الشاشات الصغيرة؛ القيمة 130% قد تضيق بعض الصفوف.',
                ),
                ('AMOLED Anti-Burn-In', 'يحرّك العناصر الثابتة بضعة بكسلات كل فترة لحماية شاشة OLED عند بقاء شاشة الاستقبال مفتوحة طويلاً.'),
                ('Read-only safe mode', 'يقفل تعديل الإعدادات الأساسية لمنع التغيير الخطأ عند تسليم الجهاز لغيرك أو على شبكات عامة.'),
              ]
            : const [
                (
                  'AMOLED Black (#000000)',
                  'Uses true black pixels to save battery on OLED displays. Enable for maximum contrast; neutral on LCD screens.',
                ),
                ('Global UI Scale', 'Adjusts UI density (85%–130%). Helpful for tablets/desktops; 130% may make narrow phone rows tighter.'),
                ('AMOLED Anti-Burn-In', 'Subtly shifts static widgets when Receive stays open for long sessions to reduce OLED burn-in risk.'),
                ('Read-only safe mode', 'Locks core settings against accidental changes when lending your device or on shared/public networks.'),
              ],
      ),
      (
        icon: Icons.download_outlined,
        title: ModStrings.guideSecReceive,
        items: isAr
            ? const [
                (
                  'RAM-only mode',
                  'يستقبل الملفات المؤقتة الصغيرة في الذاكرة/المؤقت بدون حفظ دائم في Downloads. مثالي للنصوص والصور السريعة؛ تُفقد عند التنظيف أو الإغلاق.',
                ),
                (
                  'Ephemeral transfer',
                  'يعلّم الملفات المؤقتة للتنظيف التلقائي لاحقاً للحفاظ على المساحة. لا تفعّله إذا كنت تريد أرشفة كل شيء دائماً.',
                ),
                (
                  'Auto-Extract ZIP',
                  'يفك ضغط ملفات ZIP الواردة تلقائياً في مجلد فرعي. تفعيل حذف ZIP بعد الاستخراج يوفر المساحة لكنه يزيل الأرشيف الأصلي.',
                ),
                (
                  'Sort into subfolders',
                  'ينظم الملفات تلقائياً داخل Images/ و Documents/ و APKs/ و Videos/ و Archives/. يسهّل العثور عليها لكنه يغيّر المسار المسطح.',
                ),
                ('Secure Wipe', 'يكتب أصفاراً فوق الملفات المؤقتة الحساسة قبل حذفها لمنع استعادتها. أبطأ قليلاً على الملفات الكبيرة.'),
              ]
            : const [
                (
                  'RAM-only mode',
                  'Holds quick temp transfers in memory/cache instead of permanent storage. Great for snippets; lost when cache clears or app closes.',
                ),
                (
                  'Ephemeral transfer',
                  'Flags transfers for automatic cleanup later to save storage. Avoid enabling if you want to permanently keep received files.',
                ),
                (
                  'Auto-Extract ZIP',
                  'Extracts incoming .zip files into a subfolder automatically. Enabling "Delete ZIP after" saves space but removes the original archive.',
                ),
                (
                  'Sort into subfolders',
                  'Organizes incoming files into Images/, Documents/, APKs/, Videos/, and Archives/. Cleaner browsing, though nested paths change.',
                ),
                (
                  'Secure Wipe',
                  'Overwrites sensitive temporary files before deleting them so they are harder to recover. Slightly slower on very large temp files.',
                ),
              ],
      ),
      (
        icon: Icons.upload_outlined,
        title: ModStrings.guideSecSend,
        items: isAr
            ? const [
                (
                  'Strip EXIF',
                  'يحذف بيانات الموقع الجغرافي (GPS) ومعلومات الكاميرا من نسخ الصور قبل الإرسال فقط (الأصل لا يتغير). يُنصح به عند مشاركة صور للعامة.',
                ),
                (
                  'Convert HEIC/WebP to JPG',
                  'يحوّل الصور الحديثة إلى JPG تلقائياً لتعمل على الأجهزة القديمة. قد يزيد حجم الملف قليلاً ويأخذ ثوانٍ إضافية قبل الإرسال.',
                ),
                (
                  'Skip SHA-256 (> 1 GB)',
                  'يتخطى حساب البصمة للملفات الضخمة لتسريع بدء النقل وتوفير البطارية. المقايضة: لا يتحقق تلقائياً من التلف أثناء النقل.',
                ),
                (
                  'Auto-Zip Folders',
                  'يضغط المجلد في ملف ZIP مؤقت واحد قبل الإرسال، مما يسرّع نقل مئات الملفات الصغيرة بشكل كبير. يحتاج مساحة مؤقتة كافية.',
                ),
                ('Move Instead of Copy', 'يحذف الملف الأصلي بعد تأكيد الاستلام الكامل. استخدمه بحذر فقط لتفريغ المساحة بعد التحقق.'),
              ]
            : const [
                (
                  'Strip EXIF',
                  'Removes GPS location and camera metadata from outgoing image copies (originals stay untouched). Enable for privacy when sharing photos.',
                ),
                (
                  'Convert HEIC/WebP to JPG',
                  'Converts modern formats to JPG for compatibility with older receivers. Slightly increases send prep time and file size.',
                ),
                (
                  'Skip SHA-256 (> 1 GB)',
                  'Skips checksum hashing for files over 1 GB to start transfers faster and save battery. Caveat: automatic integrity verification is skipped.',
                ),
                (
                  'Auto-Zip Folders',
                  'Packs a folder into a single temporary ZIP for much faster Wi-Fi transfer of many small files. Needs free temp storage.',
                ),
                (
                  'Move Instead of Copy',
                  'Deletes local source files after verified delivery. Use carefully when freeing space after moving backups.',
                ),
              ],
      ),
      (
        icon: Icons.wifi_lock_outlined,
        title: ModStrings.guideSecNetwork,
        items: isAr
            ? const [
                (
                  'Force IPv4',
                  'يُجبر الاكتشاف والنقل على استخدام IPv4 فقط لتجنّب تعليق بعض الراوترات أو نقاط الاتصال بسبب IPv6. قد يخفي الأجهزة التي تعمل على IPv6 فقط.',
                ),
                ('Auto-hide stale peers', 'يطوي الأجهزة غير المتصلة بعد 5 أو 15 دقيقة لإبقاء قائمة الرادار نظيفة ومرتبة.'),
                (
                  'Encrypted text QR',
                  'يشفّر النص بخوارزمية AES وكلمة مرور قبل توليد رمز QR. يجب على المستقبِل إدخال نفس كلمة المرور داخل VeSec لفك التشفير.',
                ),
                (
                  'Stop All (Panic)',
                  'يوقف فوراً مراقبة المجلدات والتأجيل الصامت (Snooze). استخدمه لإيقاف النشاط التلقائي بسرعة على شبكات غير موثوقة.',
                ),
                (
                  'Firewall Helper (Windows)',
                  'يضيف قواعد السماح TCP/UDP للمنفذ 53317 في جدار حماية Windows. يحتاج صلاحيات مسؤول عند عدم اكتشاف الأجهزة.',
                ),
              ]
            : const [
                (
                  'Force IPv4',
                  'Prioritizes IPv4 to prevent connection hangs on routers/hotspots with broken IPv6. Caveat: IPv6-only peers will not appear.',
                ),
                ('Auto-hide stale peers', 'Collapses peers inactive for 5 or 15 minutes so the Send radar stays focused on active devices.'),
                (
                  'Encrypted text QR',
                  'Encrypts text with AES and a passphrase before generating a QR code. The receiver must enter the exact passphrase in VeSec.',
                ),
                ('Stop All (Panic)', 'Immediately halts watch folders and active snooze timers. Useful on untrusted public networks.'),
                (
                  'Firewall Helper (Windows)',
                  'Adds TCP/UDP allow rules for port 53317 in Windows Firewall. Requires admin rights if peers cannot reach your PC.',
                ),
              ],
      ),
      (
        icon: Icons.chat_bubble_outline,
        title: ModStrings.guideSecChat,
        items: isAr
            ? const [
                (
                  'Live Clipboard Sync',
                  'يزامن النصوص والروابط المنسوخة تلقائياً مع جهاز مفضّل واحد فقط على نفس الشبكة. لا تفعّله إذا كنت تنسخ كلمات مرور باستمرار.',
                ),
                ('Incognito Alias', 'يستبدل اسم جهازك باسم عشوائي لإخفاء هويتك على شبكات Wi-Fi العامة أو الجامعية.'),
                ('Quiet Hours', 'يكتم الإشعارات أو يقلل الإزعاج خلال الساعات المحددة ليلاً دون إغلاق التطبيق.'),
                ('Group Chat Rooms', 'يتيح إنشاء غرف دردشة محلية متعددة الأجهزة على نفس شبكة Wi-Fi بدون إنترنت.'),
              ]
            : const [
                (
                  'Live Clipboard Sync',
                  'Auto-syncs copied text/URLs with one selected Favorite peer on the same LAN. Disable if you frequently copy passwords.',
                ),
                ('Incognito Alias', 'Masks your device name with a randomized alias on public or campus Wi-Fi networks.'),
                ('Quiet Hours', 'Reduces interruptions during scheduled nighttime hours without closing the app.'),
                ('Group Chat Rooms', 'Creates named offline LAN group rooms across selected peers without internet access.'),
              ],
      ),
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 15),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: false,
        leading: Icon(Icons.menu_book_outlined, color: colors.primary),
        title: Text(ModStrings.settingsGuideTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          ModStrings.settingsGuideSubtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (final section in sections) ...[
            const Divider(height: 16),
            Row(
              children: [
                Icon(section.icon, size: 16, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    section.title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(color: colors.primary, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final item in section.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BidiAutoText(
                      item.$1,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    BidiAutoText(
                      item.$2,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant, height: 1.35),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
