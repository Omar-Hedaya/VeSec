import 'package:localsend_app/gen/strings.g.dart';

/// Lightweight English/Arabic string helper for LocalSend Mod additions.
class ModStrings {
  ModStrings._();

  static bool get _isAr => LocaleSettings.currentLocale == AppLocale.ar;

  static const List<String> arabicFontFamilies = [
    'Noto Sans Arabic',
    'Cairo',
    'Tajawal',
    'IBM Plex Sans Arabic',
    'Almarai',
  ];

  // Send tab
  static String get pasteAndSendClipboard => _isAr ? 'لصق وإرسال الحافظة' : 'Paste & Send Clipboard';
  static String get clipboardEmpty => _isAr ? 'الحافظة فارغة' : 'Clipboard is empty';
  static String get clipboardReady => _isAr ? 'نص الحافظة جاهز — اضغط على جهاز للإرسال' : 'Clipboard text ready — tap a device to send';
  static String get favoritesOnly => _isAr ? 'المفضلة فقط' : 'Favorites only';

  // Settings - General
  static String get fontFamily => _isAr ? 'نوع الخط' : 'Font family';
  static String get defaultStartTab => _isAr ? 'التبويب الافتراضي' : 'Default start tab';
  static String get tabReceive => _isAr ? 'استلام' : 'Receive';
  static String get tabSend => _isAr ? 'إرسال' : 'Send';
  static String get tabHistory => _isAr ? 'السجل' : 'History';
  static String get backupAndRestore => _isAr ? 'النسخ الاحتياطي للإعدادات' : 'Backup & restore settings';
  static String get exportLabel => _isAr ? 'تصدير' : 'Export';
  static String get importLabel => _isAr ? 'استيراد' : 'Import';
  static String get settingsExported => _isAr ? 'تم تصدير الإعدادات بنجاح' : 'Settings exported successfully';
  static String get settingsImported => _isAr ? 'تم استيراد الإعدادات بنجاح' : 'Settings imported successfully';
  static String exportFailed(Object e) => _isAr ? 'فشل تصدير الإعدادات: $e' : 'Failed to export settings: $e';
  static String importFailed(Object e) => _isAr ? 'فشل استيراد الإعدادات: $e' : 'Failed to import settings: $e';
  static String get ignoreBatteryOptimization => _isAr ? 'استثناء من توفير الطاقة' : 'Ignore battery optimization';
  static String get batteryUnrestricted => _isAr ? 'مسموح في الخلفية' : 'Unrestricted';
  static String get batteryOptimized => _isAr ? 'اضغط لتعطيل التقييد' : 'Tap to disable optimization';

  // Settings - Receive
  static String get sortFilesIntoSubfolders => _isAr ? 'فرز الملفات في مجلدات فرعية' : 'Sort received files into subfolders';
  static String get warnBeforeAutoAcceptApk => _isAr ? 'تنبيه قبل قبول ملفات APK تلقائياً' : 'Warn before auto-accepting APK / executables';
  static String get incomingRequestSound => _isAr ? 'نغمة طلب استقبال جديد' : 'Incoming request sound';
  static String get transferCompleteSound => _isAr ? 'نغمة اكتمال النقل' : 'Transfer completed sound';
  static String get soundDefault => _isAr ? 'افتراضي' : 'Default';
  static String get soundSilent => _isAr ? 'صامت' : 'Silent';

  // Settings - Send
  static String get stripExifMetadata => _isAr ? 'حذف بيانات EXIF من الصور' : 'Strip EXIF metadata';
  static String get convertHeicWebpToJpg => _isAr ? 'تحويل صور HEIC/WebP إلى JPG' : 'Convert HEIC/WebP to JPG';
  static String get autoZipFolders => _isAr ? 'ضغط المجلدات تلقائياً قبل الإرسال' : 'Auto-zip folders before sending';
  static String get maxConcurrentTransfers => _isAr ? 'الحد الأقصى للنقل المتزامن' : 'Max concurrent transfers';
  static String get concurrentUnlimited => _isAr ? 'تلقائي (غير محدود)' : 'Default (auto)';
  static String get skipChecksumForLargeFiles => _isAr ? 'تخطي فحص SHA-256 للملفات الكبيرة' : 'Skip SHA-256 for large files (> 1 GB)';
  static String get lowStorageWarningTitle => _isAr ? 'مساحة التخزين غير كافية' : 'Low storage space';
  static String lowStorageWarningBody(String needed, String available) => _isAr
      ? 'تحتاج الملفات الواردة إلى $needed، لكن المتاح على الجهاز هو $available فقط. قد يفشل النقل قبل اكتماله.'
      : 'Incoming files need $needed, but only $available is available. The transfer may fail before completing.';
  static String get forceIpv4 => _isAr ? 'فرض استخدام IPv4' : 'Force IPv4';
  static String get maxTransferSpeed => _isAr ? 'الحد الأقصى لسرعة النقل' : 'Max transfer speed';
  static String get speedUnlimited => _isAr ? 'غير محدود' : 'Unlimited';
  static String get sendLater => _isAr ? 'إرسال لاحقاً' : 'Send later';
  static String sendLaterQueued(String alias) => _isAr ? 'تمت إضافة الملفات لقائمة الإرسال لاحقاً إلى "$alias"' : 'Queued to send later to "$alias"';
  static String deferredDeviceOnline(String alias) => _isAr ? 'الجهاز "$alias" متصل الآن — إرسال الملفات المؤجلة؟' : '"$alias" is online — send queued files?';
  static String get sendNow => _isAr ? 'إرسال الآن' : 'Send now';
  static String get accept => _isAr ? 'قبول' : 'Accept';
  static String get decline => _isAr ? 'رفض' : 'Decline';
  static String incomingRequestTitle(String alias) => _isAr ? 'طلب استقبال من $alias' : 'Incoming transfer from $alias';
  static String incomingRequestBody(int count, String size) => _isAr ? '$count ملف ($size)' : '$count file(s) ($size)';
  static String lowBatteryWarning(int level) =>
      _isAr ? 'البطارية منخفضة ($level%) — قد ينطفئ الجهاز أثناء النقل' : 'Battery is low ($level%) — device may shut down mid-transfer';
  static String get highThermalWarning =>
      _isAr ? 'درجة حرارة الجهاز مرتفعة أثناء النقل' : 'Device temperature is high during transfer';
  static String get keepGoing => _isAr ? 'متابعة' : 'Keep going';
  static String get pauseTransfer => _isAr ? 'إيقاف' : 'Stop';
  static String get autoCopyTextFavorites => _isAr ? 'نسخ النصوص من المفضلة تلقائياً' : 'Auto-copy text from favorites';
  static String get autoOpenUrlsFavorites => _isAr ? 'فتح الروابط من المفضلة تلقائياً' : 'Auto-open URLs from favorites';
  static String get sendToLastDevice => _isAr ? 'إرسال لآخر جهاز' : 'Send to last device';
  static String get duplicateFilesStrategy => _isAr ? 'عند تكرار اسم الملف' : 'Duplicate filename strategy';
  static String get conflictAutoRename => _isAr ? 'إعادة تسمية تلقائية' : 'Auto-rename';
  static String get conflictOverwrite => _isAr ? 'استبدال' : 'Overwrite';
  static String get conflictSkip => _isAr ? 'تخطي' : 'Skip';
  static String get conflictAsk => _isAr ? 'سؤال' : 'Ask';
  static String get enableHaptics => _isAr ? 'اهتزاز لمسي خفيف' : 'Haptic feedback';
  static String get notificationPrivacyMode => _isAr ? 'وضع الخصوصية في الإشعارات' : 'Hide filenames in notifications';
  static String get autoStopServer => _isAr ? 'إيقاف خادم الاستلام تلقائياً' : 'Auto-stop server timer';
  static String get autoStopOff => _isAr ? 'إيقاف' : 'Off';
  static String autoStopMinutes(int min) => _isAr ? 'بعد $min دقيقة' : 'After $min min';
  static String get receiveOnceMode => _isAr ? 'استلام مرة واحدة فقط' : 'Receive once mode';
  static String get touchLock => _isAr ? 'قفل اللمس' : 'Touch lock';
  static String get touchLockedHint => _isAr ? 'الشاشة مقفلة أثناء النقل — اضغط لفترة طويلة لإلغاء القفل' : 'Touch locked — press & hold to unlock';
  static String get transferStats => _isAr ? 'إحصائيات النقل' : 'Transfer stats';
  static String get totalFiles => _isAr ? 'إجمالي الملفات' : 'Total files';
  static String get totalData => _isAr ? 'إجمالي البيانات' : 'Total data';
  static String get largestFile => _isAr ? 'أكبر ملف' : 'Largest file';
  static String get exportCsv => _isAr ? 'تصدير CSV' : 'Export CSV';
  static String get csvExported => _isAr ? 'تم تصدير السجل بصيغة CSV' : 'History exported to CSV';
  static String get privateIncomingBody => _isAr ? 'طلب استقبال ملف جديد' : 'New incoming transfer request';

  // Chat tab
  static String get chatTab => _isAr ? 'الدردشة' : 'Chat';
  static String get noChatDevices => _isAr ? 'لا توجد أجهزة متاحة أو محادثات بعد' : 'No devices or conversations yet';
  static String get typeMessageHint => _isAr ? 'اكتب رسالة...' : 'Type a message...';
  static String get clearChat => _isAr ? 'مسح المحادثة' : 'Clear Chat';
  static String get clearChatTitle => _isAr ? 'مسح المحادثة؟' : 'Clear Chat?';
  static String clearChatBody(String alias) =>
      _isAr ? 'سيتم حذف جميع الرسائل مع "$alias" من هذا الجهاز.' : 'All messages with "$alias" will be removed from this device.';
  static String get deviceOfflineCannotChat => _isAr ? 'الجهاز غير متصل حالياً على الشبكة المحلية' : 'Device is currently offline on the LAN';
  static String get attachFile => _isAr ? 'إرفاق ملف / صورة' : 'Attach file / image';
  static String get onlineLabel => _isAr ? 'متصل' : 'Online';
  static String get offlineLabel => _isAr ? 'غير متصل' : 'Offline';
  static String get messageCopied => _isAr ? 'تم نسخ الرسالة' : 'Message copied';
  static String get chatTrustedOnlyNote =>
      _isAr ? 'الرسائل من الأجهزة المفضلة تُضاف تلقائياً. الأجهزة غير المعروفة تتطلب تأكيداً.' : 'Favorites append directly. Unknown devices require confirmation.';

  // History
  static String get searchHistoryHint => _isAr ? 'ابحث في الملفات أو المرسلين...' : 'Search files or senders...';
  static String get noMatchingFiles => _isAr ? 'لا توجد ملفات مطابقة' : 'No matching files';
  static String get filterAll => _isAr ? 'الكل' : 'All';
  static String get filterImages => _isAr ? 'الصور' : 'Images';
  static String get filterDocuments => _isAr ? 'المستندات' : 'Documents';
  static String get filterApks => _isAr ? 'APK' : 'APKs';
  static String get filterVideos => _isAr ? 'الفيديو' : 'Videos';
  static String get filterOthers => _isAr ? 'أخرى' : 'Others';
  static String get copyPath => _isAr ? 'نسخ المسار' : 'Copy path';
  static String get pathCopied => _isAr ? 'تم نسخ مسار الملف' : 'File path copied to clipboard';
  static String get sha256Checksum => _isAr ? 'بصمة SHA-256' : 'SHA-256 Checksum';
  static String get sha256Copied => _isAr ? 'تم نسخ بصمة SHA-256' : 'SHA-256 checksum copied';
  static String get fileNotFound => _isAr ? 'الملف غير موجود على الجهاز.' : 'File not found on device storage.';
  static String get checksumError => _isAr ? 'تعذر حساب البصمة.' : 'Unable to calculate checksum.';
  static String get copy => _isAr ? 'نسخ' : 'Copy';
  static String get copied => _isAr ? 'تم النسخ' : 'Copied';
  static String get deleteFromStorage => _isAr ? 'حذف الملف من الجهاز' : 'Delete file from storage';
  static String get deleteFromStorageTitle => _isAr ? 'حذف الملف من الجهاز؟' : 'Delete file from storage?';
  static String deleteFromStorageBody(String name) =>
      _isAr ? 'سيتم حذف "$name" نهائياً من جهازك وإزالته من السجل.' : 'This will permanently delete "$name" from your device and remove it from history.';
  static String get fileDeleted => _isAr ? 'تم حذف الملف من الجهاز' : 'File deleted from storage';
  static String deleteFailed(Object e) => _isAr ? 'تعذر حذف الملف: $e' : 'Could not delete file: $e';
  static String get viewTextCode => _isAr ? 'عرض النص / الكود' : 'View text / code';
  static String get couldNotReadFile => _isAr ? 'تعذر قراءة محتوى الملف.' : 'Could not read file contents.';

  // Home / Exit
  static String get pressBackAgainToExit => _isAr ? 'اضغط رجوع مرة أخرى للخروج' : 'Press back again to exit';
  static String get directSendReady => _isAr ? 'تم تجهيز الملف للإرسال المباشر' : 'File prepared for direct send';
  static String directSendTargetNotFound(String target) =>
      _isAr ? 'لم يتم العثور على الجهاز "$target" — اختره يدوياً' : 'Target device "$target" not found — select manually';
}
