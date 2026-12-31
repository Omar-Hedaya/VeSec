import 'package:localsend_app/gen/strings.g.dart';

/// Lightweight English/Arabic string helper for VeSec additions.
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
  static String get sortFilesIntoSubfolders => _isAr ? 'فرز الملفات تلقائياً حسب النوع' : 'Auto-sort received files by category';
  static String get downloadPathLabel => _isAr ? 'مسار حفظ الملفات' : 'Download Path';
  static String get openFolderLabel => _isAr ? 'فتح المجلد' : 'Open Folder';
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
  static String deferredDeviceOnline(String alias) =>
      _isAr ? 'الجهاز "$alias" متصل الآن — إرسال الملفات المؤجلة؟' : '"$alias" is online — send queued files?';
  static String get sendNow => _isAr ? 'إرسال الآن' : 'Send now';
  static String get accept => _isAr ? 'قبول' : 'Accept';
  static String get decline => _isAr ? 'رفض' : 'Decline';
  static String incomingRequestTitle(String alias) => _isAr ? 'طلب استقبال من $alias' : 'Incoming transfer from $alias';
  static String incomingRequestBody(int count, String size) => _isAr ? '$count ملف ($size)' : '$count file(s) ($size)';
  static String lowBatteryWarning(int level) =>
      _isAr ? 'البطارية منخفضة ($level%) — قد ينطفئ الجهاز أثناء النقل' : 'Battery is low ($level%) — device may shut down mid-transfer';
  static String get highThermalWarning => _isAr ? 'درجة حرارة الجهاز مرتفعة أثناء النقل' : 'Device temperature is high during transfer';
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
  static String get chatTrustedOnlyNote => _isAr
      ? 'الرسائل من الأجهزة المفضلة تُضاف تلقائياً. الأجهزة غير المعروفة تتطلب تأكيداً.'
      : 'Favorites append directly. Unknown devices require confirmation.';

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
  static String deleteFromStorageBody(String name) => _isAr
      ? 'سيتم حذف "$name" نهائياً من جهازك وإزالته من السجل.'
      : 'This will permanently delete "$name" from your device and remove it from history.';
  static String get fileDeleted => _isAr ? 'تم حذف الملف من الجهاز' : 'File deleted from storage';
  static String deleteFailed(Object e) => _isAr ? 'تعذر حذف الملف: $e' : 'Could not delete file: $e';
  static String get viewTextCode => _isAr ? 'عرض النص / الكود' : 'View text / code';
  static String get couldNotReadFile => _isAr ? 'تعذر قراءة محتوى الملف.' : 'Could not read file contents.';

  // Home / Exit
  static String get pressBackAgainToExit => _isAr ? 'اضغط رجوع مرة أخرى للخروج' : 'Press back again to exit';
  static String get directSendReady => _isAr ? 'تم تجهيز الملف للإرسال المباشر' : 'File prepared for direct send';
  static String directSendTargetNotFound(String target) =>
      _isAr ? 'لم يتم العثور على الجهاز "$target" — اختره يدوياً' : 'Target device "$target" not found — select manually';

  // Phase 5: Voice Notes, Screenshot, Clipboard Sync, Ping, Updates, Quarantine
  static String get recordVoiceNote => _isAr ? 'تسجيل رسالة صوتية' : 'Record voice note';
  static String get stopRecording => _isAr ? 'إيقاف التسجيل' : 'Stop recording';
  static String get voiceNote => _isAr ? 'رسالة صوتية' : 'Voice note';
  static String get voiceNoteUnavailable =>
      _isAr ? 'تسجيل الصوت غير متاح على هذا النظام حالياً' : 'Voice recording is not available on this platform yet';
  static String get voiceNoteNoMicrophone => _isAr ? 'لم يتم العثور على ميكروفون متصل بهذا الجهاز' : 'No microphone input device detected';
  static String get voiceNotePermissionDenied =>
      _isAr ? 'تم رفض إذن الميكروفون. يرجى السماح بالوصول من إعدادات النظام.' : 'Microphone permission denied. Please enable it in system settings.';
  static String voiceNoteRecordFailed(String reason) => _isAr ? 'تعذر تسجيل الصوت: $reason' : 'Could not record audio: $reason';
  static String get playVoiceNote => _isAr ? 'تشغيل' : 'Play';
  static String get quickScreenshot => _isAr ? 'لقطة شاشة سريعة' : 'Quick screenshot';
  static String get screenshotFailed => _isAr ? 'تعذر التقاط لقطة الشاشة' : 'Could not capture screenshot';
  static String get liveClipboardSync => _isAr ? 'مزامنة الحافظة المباشرة' : 'Live clipboard sync';
  static String get liveClipboardSyncDesc =>
      _isAr ? 'مزامنة النصوص/الروابط تلقائياً مع جهاز مفضل واحد' : 'Auto-sync copied text/URLs with one trusted device';
  static String get syncOff => _isAr ? 'متوقف' : 'Off';
  static String get checkForUpdates => _isAr ? 'التحقق من التحديثات' : 'Check for updates';
  static String get checkingUpdates => _isAr ? 'جاري التحقق من التحديثات...' : 'Checking for updates...';
  static String updateAvailable(String version) => _isAr ? 'يتوفر تحديث جديد: $version' : 'Update available: $version';
  static String get upToDate => _isAr ? 'أنت تمتلك أحدث إصدار' : 'You are up to date';
  static String get noPublishedRelease => _isAr ? 'لا يوجد إصدار منشور بعد' : 'No published release yet';
  static String get updateRateLimited => _isAr ? 'تم تجاوز حد طلبات GitHub، حاول لاحقاً' : 'GitHub rate limit reached. Try again later.';
  static String get updateInvalidResponse => _isAr ? 'استجابة غير متوقعة من خادم التحديثات' : 'Unexpected response from update server';
  static String get updateCheckFailed => _isAr ? 'تعذر التحقق من التحديثات' : 'Could not check for updates';
  static String get downloadUpdate => _isAr ? 'تنزيل التحديث' : 'Download update';
  static String get downloadingUpdate => _isAr ? 'جاري تنزيل التحديث...' : 'Downloading update...';
  static String get installingUpdate => _isAr ? 'جاري فتح المثبّت...' : 'Opening installer...';
  static String get installPermissionRequired => _isAr ? 'مطلوب إذن التثبيت' : 'Install permission required';
  static String get installPermissionDesc => _isAr
      ? 'اسمح لتطبيق VeSec بتثبيت التحديثات من الإعدادات ثم حاول مرة أخرى.'
      : 'Allow VeSec to install updates in system settings, then try again.';
  static String get openSettings => _isAr ? 'فتح الإعدادات' : 'Open settings';
  static String get updateDownloadFailed => _isAr ? 'فشل تنزيل التحديث' : 'Failed to download update';
  static String get verifyingUpdate => _isAr ? 'جاري التحقق من سلامة الملف...' : 'Verifying checksum...';
  static String get updateChecksumMismatch =>
      _isAr ? 'فشل التحقق من SHA-256؛ تم إلغاء التثبيت لحمايتك.' : 'SHA-256 checksum mismatch; installation aborted for safety.';
  static String get updateIncompleteDownload => _isAr ? 'التنزيل غير مكتمل أو الملف تالف' : 'Download is incomplete or corrupted';
  static String get updateInstallFailed => _isAr ? 'تعذر تشغيل مثبّت التطبيق' : 'Could not launch APK installer';
  static String get updateNow => _isAr ? 'تحديث الآن' : 'Update Now';
  static String get extractingUpdate => _isAr ? 'جاري استخراج التحديث...' : 'Extracting update...';
  static String get relaunchingApp => _isAr ? 'جاري إعادة تشغيل التطبيق...' : 'Relaunching...';
  static String get cancel => _isAr ? 'إلغاء' : 'Cancel';
  static String get dismiss => _isAr ? 'إغلاق' : 'Dismiss';
  static String get viewDetails => _isAr ? 'عرض التفاصيل' : 'View Details';
  static String get noReleaseNotes => _isAr ? 'لا توجد تفاصيل إضافية لهذا الإصدار.' : 'No additional details for this release.';
  static String get updateDryRunTitle => _isAr ? 'تجربة فحص التحديث (Dry Run)' : 'Test Update Check (Dry Run)';
  static String get updateDryRunSub => _isAr
      ? 'يفحص GitHub و version.json ويعرض النتائج بدون تنزيل أو تثبيت'
      : 'Checks GitHub & version.json and shows results without downloading or installing';
  static String get updateDryRunDialogTitle => _isAr ? 'نتيجة فحص التحديث (Dry Run)' : 'Update Check Dry Run Result';
  static String get updateDryRunNoDownloadNote =>
      _isAr ? 'وضع التجربة فقط — لم يتم تنزيل أو تثبيت أي ملفات.' : 'Dry run only — nothing was downloaded or installed.';
  static String get updateDryRunWouldUpdate => _isAr ? 'نعم — سيتم عرض التحديث وتنزيله' : 'Yes — an update would be triggered';
  static String get updateDryRunNoUpdate => _isAr ? 'لا — النسخة الحالية هي الأحدث' : 'No — already up to date';
  static String get updateDryRunCopied => _isAr ? 'تم نسخ تفاصيل الفحص' : 'Dry run details copied';
  static String get windowsUpdateBatHint => _isAr
      ? 'على Windows: يمكنك أيضًا تشغيل ملف Update-VeSec.bat بجانب VeSec.exe لتطبيق التحديث بأمان.'
      : 'On Windows: you can also run Update-VeSec.bat next to VeSec.exe to apply the update safely.';
  static String unreadMessagesDivider(int count) {
    if (!_isAr) {
      return count == 1 ? '1 unread message' : '$count unread messages';
    }
    if (count == 1) return 'رسالة واحدة غير مقروءة';
    if (count == 2) return 'رسالتان غير مقروءتان';
    if (count >= 3 && count <= 10) return '$count رسائل غير مقروءة';
    return '$count رسالة غير مقروءة';
  }

  static String buildShaLabel(String sha) => _isAr ? 'رقم البناء: $sha' : 'Build: $sha';
  static String get copyMessage => _isAr ? 'نسخ' : 'Copy';
  static String get deleteMessage => _isAr ? 'حذف محلياً' : 'Delete locally';
  static String get messageDeleted => _isAr ? 'تم حذف الرسالة محلياً' : 'Message deleted locally';
  static String get chatSearchHint => _isAr ? 'ابحث في الرسائل والملفات...' : 'Search messages & files...';
  static String get chatSearchTooltip => _isAr ? 'بحث في المحادثة' : 'Search chat';
  static String get chatFilterAll => _isAr ? 'الكل' : 'All';
  static String get chatFilterFiles => _isAr ? 'ملفات' : 'Files';
  static String get chatFilterLinks => _isAr ? 'روابط' : 'Links';
  static String get chatFilterVoice => _isAr ? 'ريكوردات' : 'Voice';
  static String get chatFilterTitle => _isAr ? 'تصفية الرسائل' : 'Filter messages';
  static String chatFilterMenuLabel(String current) => _isAr ? 'تصفية: $current' : 'Filter: $current';
  static String get chatNoMatches => _isAr ? 'لا توجد رسائل مطابقة' : 'No matching messages';
  static String get peerInfoTitle => _isAr ? 'معلومات الجهاز' : 'Device Info';
  static String get moreActions => _isAr ? 'خيارات إضافية' : 'More actions';
  static String get updateStageDownloading => _isAr ? 'جارٍ تنزيل التحديث...' : 'Downloading update...';
  static String get updateStageVerifying => _isAr ? 'جارٍ التحقق من سلامة الملف...' : 'Verifying SHA-256 checksum...';
  static String get updateStageInstalling => _isAr ? 'جارٍ فك الضغط وتثبيت التحديث...' : 'Extracting and installing update...';
  static String get updateStageRelaunching => _isAr ? 'جارٍ إعادة تشغيل التطبيق...' : 'Relaunching VeSec...';
  static String get updateOpenInBrowser => _isAr ? 'فتح في المتصفح' : 'Open in browser';
  static String get chatMessageSoundLabel => _isAr ? 'صوت إشعارات الرسائل' : 'Chat message sound';
  static String get chatMessageSoundSub => _isAr ? 'تشغيل نغمة خفيفة عند وصول رسالة دردشة جديدة' : 'Play a distinct sound for incoming chat messages';
  static String get transferSoundLabel => _isAr ? 'صوت اكتمال نقل الملفات' : 'Transfer complete sound';
  static String get transferSoundSub => _isAr ? 'تشغيل نغمة تنبيه عند اكتمال استلام الملفات' : 'Play an alert sound when file transfers finish';
  static String get resetSettingsTitle => _isAr ? 'إعادة تعيين الإعدادات الافتراضية' : 'Reset settings to defaults';
  static String get resetSettingsConfirm => _isAr
      ? 'سيتم إعادة ضبط المظهر، نمط الدردشة، الخلفية، الكثافة، وأصوات الإشعارات للإعدادات الافتراضية دون حذف السجل أو الأجهزة المقترنة.'
      : 'Resets UI, chat style, theme, background, density, and notification sounds to defaults without wiping history or paired devices.';
  static String get resetSettingsDone => _isAr ? 'تمت إعادة تعيين الإعدادات الافتراضية' : 'Settings reset to defaults';
  static String get chatAttachmentMissing => _isAr
      ? 'تم حذف الملف المؤقت من ذاكرة الجهاز، أعد إرساله أو افتحه من مجلد التنزيلات'
      : 'The temporary file was cleared from device cache. Resend it or open it from your Downloads folder.';
  static String get chatThemeTitle => _isAr ? 'مظهر الدردشة' : 'Chat Theme & Style';
  static String get bgDoodle => _isAr ? 'نمط زخرفي' : 'Doodle';
  static String get bgWhatsappDoodle => _isAr ? 'نقش واتساب' : 'WhatsApp Doodle';
  static String get bgCustomSolid => _isAr ? 'لون مخصص' : 'Solid Color';
  static String get bgCustomGradient => _isAr ? 'تدرج مخصص' : 'Custom Gradient';
  static String get bgCustomImage => _isAr ? 'صورة خلفية' : 'Custom Image';
  static String get styleTail => _isAr ? 'iOS / Telegram (بذيل)' : 'iOS / Telegram (Tail)';
  static String get styleNeon => _isAr ? 'إطار مضيء (Neon)' : 'Neon Outline';
  static String get styleMinimal => _isAr ? 'مسطّح بدون إطار' : 'Minimal Flat';
  static String get chatBubbleColorsTitle => _isAr ? 'ألوان الفقاعات' : 'Bubble Colors';
  static String get chatSentColor => _isAr ? 'لون فقاعة الإرسال' : 'Outgoing Bubble';
  static String get chatSentColor2 => _isAr ? 'اللون الثاني للتدرج' : 'Gradient Secondary';
  static String get chatRecvColor => _isAr ? 'لون فقاعة الاستقبال' : 'Incoming Bubble';
  static String get chatTextAccentColor => _isAr ? 'لون النص والوقت' : 'Text / Time Accent';
  static String get chatResetColors => _isAr ? 'استعادة الافتراضي' : 'Reset Colors';
  static String get chatPickColorTitle => _isAr ? 'اختر لوناً' : 'Pick a Color';
  static String get chatHexLabel => _isAr ? 'كود اللون (Hex)' : 'Hex Color';
  static String get chatUseDefaultColor => _isAr ? 'افتراضي' : 'Default';
  static String get chatDoodleOpacity => _isAr ? 'شفافية النقش' : 'Pattern Opacity';
  static String get chatBgColor => _isAr ? 'لون الخلفية' : 'Background Color';
  static String get chatGradStart => _isAr ? 'لون البداية' : 'Start Color';
  static String get chatGradEnd => _isAr ? 'لون النهاية' : 'End Color';
  static String get chatGradAngle => _isAr ? 'اتجاه التدرج' : 'Gradient Direction';
  static String get chatAngleVertical => _isAr ? 'عمودي' : 'Vertical';
  static String get chatAngleHorizontal => _isAr ? 'أفقي' : 'Horizontal';
  static String get chatAngleDiagonal => _isAr ? 'قطري' : 'Diagonal';
  static String get chatPickWallpaper => _isAr ? 'اختيار صورة خلفية' : 'Choose Wallpaper';
  static String get chatRemoveWallpaper => _isAr ? 'إزالة الصورة' : 'Remove Wallpaper';
  static String get chatWallpaperDim => _isAr ? 'درجة التعتيم' : 'Dim Overlay';
  static String get chatWallpaperBlur => _isAr ? 'درجة التمويه (Blur)' : 'Blur';
  static String get chatLivePreview => _isAr ? 'معاينة مباشرة' : 'Live Preview';
  static String get mediaLinksDocs => _isAr ? 'الوسائط والروابط والمستندات' : 'Media, Links & Docs';
  static String get threadStorageUsage => _isAr ? 'المساحة المستخدمة' : 'Storage used';
  static String get chatLockLabel => _isAr ? 'قفل وإخفاء المحادثة' : 'Lock / hide chat';
  static String get chatLockSub => _isAr ? 'إخفاء المحادثة من القائمة الرئيسية' : 'Hide this thread from the main chat list';
  static String get showHiddenChats => _isAr ? 'عرض المخفية' : 'Show hidden';
  static String get messageDeletedPlaceholder => _isAr ? 'تم حذف هذه الرسالة' : 'This message was deleted';
  static String get deleteAsPlaceholder => _isAr ? 'حذف مع إشعار' : 'Delete (keep notice)';
  static String get jumpToLatest => _isAr ? 'الانتقال للأحدث' : 'Jump to latest';
  static String get sampleIncomingMsg => _isAr ? 'مرحباً! وصلتك الملفات؟' : 'Hey! Did you get the files?';
  static String get sampleOutgoingMsg => _isAr ? 'أيوه، وصلت بسرعة جداً' : 'Yes, arrived super fast!';
  static String get updaterLaunchFailed => _isAr ? 'تعذر تشغيل أداة التحديث' : 'Could not launch updater';
  static String get alwaysTrustDevice => _isAr ? 'الوثوق بهذا الجهاز دائماً' : 'Always trust this device';
  static String get alwaysTrustEnabled => _isAr ? 'تم تفعيل الثقة الدائمة بهذا الجهاز' : 'Device marked as always trusted';
  static String get alwaysTrustDisabled => _isAr ? 'تم إلغاء الثقة الدائمة بهذا الجهاز' : 'Removed from always trusted devices';
  static String get recordingVoiceNote => _isAr ? 'جاري تسجيل رسالة صوتية...' : 'Recording voice note...';
  static String get cancelRecording => _isAr ? 'إلغاء التسجيل' : 'Cancel recording';
  static String get voiceRecordingCancelled => _isAr ? 'تم إلغاء التسجيل وحذف الملف' : 'Recording cancelled';
  static String get resetScale => _isAr ? 'إعادة تعيين إلى 100%' : 'Reset to 100%';
  static String get openExternally => _isAr ? 'فتح' : 'Open';
  static String get openWith => _isAr ? 'فتح باستخدام' : 'Open with';
  static String get quarantineWarningBadge => _isAr ? 'ملف غير موثوق' : 'Untrusted exec';
  static String get quarantineWarningTitle => _isAr ? 'تحذير أمني' : 'Security Warning';
  static String quarantineWarningBody(String name) => _isAr
      ? 'الملف "$name" هو ملف تنفيذي قد يكون خطيراً. هل أنت متأكد أنك تريد فتحه؟'
      : '"$name" is an executable file from an unknown source. Are you sure you want to open it?';
  static String get openAnyway => _isAr ? 'فتح على أي حال' : 'Open anyway';
  static String pingMs(int ms) => '${ms}ms';

  // Phase 6: ZIP Preview, Pinned Files, Quiet Hours, Shared Folder, Tags, Notes, Captions
  static String get zipPreviewTitle => _isAr ? 'محتويات الأرشيف' : 'ZIP Archive Preview';
  static String get extractHere => _isAr ? 'استخراج هنا' : 'Extract here';
  static String extractedTo(String path) => _isAr ? 'تم الاستخراج إلى: $path' : 'Extracted to: $path';
  static String extractFailed(Object e) => _isAr ? 'فشل الاستخراج: $e' : 'Extraction failed: $e';
  static String get pinnedQuickFiles => _isAr ? 'الملفات المثبتة السريعة' : 'Pinned quick files';
  static String get pinFile => _isAr ? 'تثبيت ملف' : 'Pin file';
  static String get quietHours => _isAr ? 'ساعات الهدوء المجدولة' : 'Scheduled quiet hours';
  static String quietHoursRange(int start, int end) => _isAr
      ? 'من ${start.toString().padLeft(2, '0')}:00 إلى ${end.toString().padLeft(2, '0')}:00'
      : '${start.toString().padLeft(2, '0')}:00 – ${end.toString().padLeft(2, '0')}:00';
  static String get sharedFolderOptIn => _isAr ? 'مشاركة مجلد للأجهزة الموثوقة' : 'Share folder with trusted devices';
  static String get sharedFolderDesc =>
      _isAr ? 'السماح للأجهزة المفضلة بتصفح وسحب ملفات هذا المجلد' : 'Allow paired favorites to browse and pull files';
  static String get pickSharedFolder => _isAr ? 'اختيار مجلد' : 'Pick folder';
  static String get addTransferNote => _isAr ? 'إضافة ملاحظة / وصف' : 'Add note / caption';
  static String get transferNoteHint => _isAr ? 'اكتب ملاحظة اختيارية للمستقبل...' : 'Optional caption for the receiver...';
  static String get deviceTagsAndNotes => _isAr ? 'الوسوم والملاحظات والمجلد' : 'Tags, note & save folder';
  static String get customSaveFolder => _isAr ? 'مجلد حفظ مخصص لهذا الجهاز' : 'Custom save folder for this device';
  static String get tagsLabel => _isAr ? 'الوسوم (مفصولة بفاصلة)' : 'Tags (comma separated)';
  static String get noteLabel => _isAr ? 'ملاحظة خاصة' : 'Private note';
  static String get resetDefault => _isAr ? 'إعادة للافتراضي' : 'Reset to default';

  // Phase 7: Batch URLs, Thumbnail Blur, Cache Cleaner, Image Compression, Groups, Auto-Backup, Summary, Swipe
  static String get batchUrlSender => _isAr ? 'إرسال روابط متعددة' : 'Batch URL sender';
  static String get batchUrlHint => _isAr ? 'الصق رابطاً في كل سطر...' : 'Paste one URL per line...';
  static String get openAllUrls => _isAr ? 'فتح الكل' : 'Open all';
  static String urlsCount(int count) => _isAr ? '$count روابط' : '$count URLs';
  static String get blurIncomingThumbnails => _isAr ? 'تمويه معاينة الصور الواردة للخصوصية' : 'Blur incoming image thumbnails';
  static String get cacheCleaner => _isAr ? 'تنظيف الذاكرة المؤقتة' : 'One-tap cache cleaner';
  static String cacheSizeLabel(String size) => _isAr ? 'الحجم المؤقت: $size (الملفات المستلمة محفوظة)' : 'Temp cache: $size (received files kept)';
  static String get cleanCache => _isAr ? 'تنظيف' : 'Clean';
  static String cacheCleaned(String size) => _isAr ? 'تم تنظيف $size من الملفات المؤقتة' : 'Cleaned $size of temporary cache';
  static String get imageCompression => _isAr ? 'ضغط الصور قبل الإرسال' : 'Image compression before send';
  static String get compressionOriginal => _isAr ? 'أصلي' : 'Original';
  static String get compressionHigh => _isAr ? 'عالي (80%)' : 'High (80%)';
  static String get compressionCompact => _isAr ? 'مضغوط (Compact)' : 'Compact';
  static String get deviceGroups => _isAr ? 'مجموعات الأجهزة' : 'Device groups';
  static String get createGroup => _isAr ? 'إنشاء مجموعة' : 'Create group';
  static String get groupNameHint => _isAr ? 'اسم المجموعة (مثلاً: أجهزتي)' : 'Group name (e.g. My Devices)';
  static String get noGroupsYet => _isAr ? 'لا توجد مجموعات أجهزة بعد' : 'No device groups yet';
  static String get autoBackupDaily => _isAr ? 'نسخ احتياطي يومي للسجل والدردشة' : 'Daily auto-backup of history & chat';
  static String get autoBackupDesc => _isAr ? 'يحفظ في Documents/VeSec_Backup' : 'Saves to Documents/VeSec_Backup';
  static String get backupNow => _isAr ? 'نسخ الآن' : 'Backup now';
  static String backupSaved(String path) => _isAr ? 'تم حفظ النسخة الاحتياطية: $path' : 'Backup saved: $path';
  static String preSendSummary(int count, String size, String eta) =>
      _isAr ? '$count ملف • $size • الوقت التقريبي: $eta' : '$count file(s) • $size • Est. ETA: $eta';
  static String get sendAgain => _isAr ? 'إرسال مجدداً' : 'Send again';
  static String get removeFromHistory => _isAr ? 'إزالة من السجل' : 'Remove from history';

  // Phase 8: Batch Rename, Quick Connect, Long Text, Sparkline, Timestamps, Incognito, Power Action, Boot/SSID
  static String get batchRename => _isAr ? 'إعادة تسمية مجمعة' : 'Batch rename';
  static String get renamePrefixHint => _isAr ? 'بادئة الاسم (مثال: photo_)' : 'Prefix (e.g. photo_)';
  static String get renameApplied => _isAr ? 'تم تطبيق الأسماء الجديدة للإرسال فقط' : 'Updated transfer names (originals untouched)';
  static String get quickConnect => _isAr ? 'اتصال سريع (IP:Port)' : 'Quick connect (IP:Port)';
  static String get quickConnectHint => '192.168.1.10:53317';
  static String get recentConnections => _isAr ? 'الاتصالات الأخيرة' : 'Recent connections';
  static String get invalidEndpoint => _isAr ? 'صيغة عنوان غير صالحة' : 'Invalid IP:Port format';
  static String get preserveTimestamps => _isAr ? 'الحفاظ على تاريخ تعديل الملف' : 'Preserve file modified date';
  static String get incognitoMode => _isAr ? 'وضع التخفي (اسم عشوائي)' : 'Incognito alias mode';
  static String get incognitoModeDesc =>
      _isAr ? 'إخفاء نوع الجهاز واستخدام اسم مؤقت على الشبكات العامة' : 'Mask alias and hide device model on public Wi-Fi';
  static String get windowsPostAction => _isAr ? 'إجراء بعد النقل (Windows)' : 'Post-transfer action (Windows)';
  static String get actionNone => _isAr ? 'بدون إجراء' : 'None';
  static String get actionSound => _isAr ? 'تشغيل صوت' : 'Play sound';
  static String get actionSleep => _isAr ? 'وضع السكون' : 'Sleep';
  static String get actionShutdown => _isAr ? 'إيقاف التشغيل (60 ثانية)' : 'Shutdown (60s)';
  static String get autoStartOnBoot => _isAr ? 'التشغيل التلقائي عند بدء النظام' : 'Auto-start on boot';
  static String get homeWifiSsid => _isAr ? 'شبكة Wi-Fi المنزلية (اختياري)' : 'Home Wi-Fi SSID (optional)';
  static String get scanQrQuick => _isAr ? 'مسح رمز QR' : 'Scan QR';

  // Phase 9: Scheduled Send, Auto-Extract ZIP, Free Space, Command Palette, App Lock, Duplicates, Startup Tab
  static String get scheduleSend => _isAr ? 'جدولة الإرسال' : 'Schedule send';
  static String get scheduledTasks => _isAr ? 'المهام المجدولة' : 'Scheduled';
  static String get noScheduledTasks => _isAr ? 'لا توجد مهام مجدولة حالياً' : 'No scheduled sends yet';
  static String get pickDateAndTime => _isAr ? 'اختر التاريخ والوقت' : 'Pick date & time';
  static String get repeatOnce => _isAr ? 'مرة واحدة' : 'Once';
  static String get repeatDaily => _isAr ? 'يومياً' : 'Daily';
  static String get repeatWeekly => _isAr ? 'أسبوعياً' : 'Weekly';
  static String get runNow => _isAr ? 'تشغيل الآن' : 'Run now';
  static String get waitingForDevice => _isAr ? 'بانتظار اتصال الجهاز...' : 'Waiting for device...';
  static String scheduledSaved(String when) => _isAr ? 'تمت جدولة الإرسال في: $when' : 'Scheduled for: $when';
  static String get autoExtractZip => _isAr ? 'فك ضغط ملفات ZIP تلقائياً' : 'Auto-extract incoming ZIP';
  static String get deleteZipAfterExtract => _isAr ? 'حذف ملف ZIP بعد الفك' : 'Delete ZIP after extraction';
  static String availableSpace(String size) => _isAr ? 'المساحة المتاحة: $size' : 'Available: $size';
  static String get commandPaletteHint => _isAr ? 'ابحث عن أمر أو تبويب...' : 'Type a command or tab...';
  static String get appLock => _isAr ? 'قفل التطبيق برمز PIN' : 'App lock (PIN)';
  static String get appLockDesc => _isAr ? 'طلب رمز PIN عند فتح التطبيق أو الإعدادات' : 'Require PIN to open app or settings';
  static String get enterPinTitle => _isAr ? 'تعيين رمز PIN (4 أرقام)' : 'Set 4-digit PIN';
  static String get duplicateDetectedTitle => _isAr ? 'ملف مكرر' : 'Duplicate file detected';
  static String duplicateDetectedBody(String name) =>
      _isAr ? 'تم نقل "$name" مسبقاً خلال 24 ساعة. ماذا تريد أن تفعل؟' : '"$name" was already transferred within 24 hours. Choose an action:';
  static String get startupTabLabel => _isAr ? 'تبويب بدء التشغيل' : 'Startup tab';
  static String get tabChat => _isAr ? 'الدردشة' : 'Chat';
  static String get tabLastUsed => _isAr ? 'آخر تبويب' : 'Last used';
  static String get toggleServerAction => _isAr ? 'تشغيل/إيقاف الخادم' : 'Toggle server';
  static String get openHistoryAction => _isAr ? 'فتح السجل' : 'Open history';
  static String get openScheduledAction => _isAr ? 'المهام المجدولة' : 'Open scheduled';

  // Phase 10: Hotspot QR, Watch Folder, Bandwidth, Encrypted Notes, Scratchpad, Safe SSID, Safe Mode, Merge Chat
  static String get createLocalNetwork => _isAr ? 'إنشاء شبكة محلية' : 'Create local network';
  static String get hotspotQrTitle => _isAr ? 'نقطة الاتصال ورمز Wi-Fi' : 'Local Hotspot & Wi-Fi QR';
  static String get hotspotSsidLabel => _isAr ? 'اسم الشبكة (SSID)' : 'Network name (SSID)';
  static String get hotspotPasswordLabel => _isAr ? 'كلمة مرور الشبكة' : 'Network password';
  static String get openHotspotSettings => _isAr ? 'فتح إعدادات نقطة الاتصال' : 'Open hotspot settings';
  static String get hotspotScanHint => _isAr ? 'امسح الرمز من الجهاز الآخر للاتصال مباشرة' : 'Scan from the peer device to join directly';
  static String get watchFolder => _isAr ? 'مجلد المراقبة (إرسال تلقائي)' : 'Watch folder (auto-send)';
  static String get watchFolderDesc => _isAr ? 'مراقبة مجلد وإرسال الملفات الجديدة تلقائياً' : 'Monitor a folder and auto-send new files';
  static String get bandwidthUsage => _isAr ? 'استهلاك البيانات' : 'Bandwidth usage';
  static String sentReceivedSummary(String sent, String recv) => _isAr ? 'مُرسل: $sent • مُستلم: $recv' : 'Sent: $sent • Received: $recv';
  static String get encryptedMessageLabel => _isAr ? 'رسالة مشفرة بكلمة مرور' : 'Password-protected message';
  static String get enterPasswordToDecrypt => _isAr ? 'أدخل كلمة المرور لفك التشفير' : 'Enter password to decrypt';
  static String get wrongPassword => _isAr ? 'كلمة المرور غير صحيحة' : 'Wrong password';
  static String get scratchpadTitle => _isAr ? 'مفكرة سريعة للإرسال' : 'Quick scratchpad';
  static String get scratchpadHint => _isAr ? 'اكتب أو الصق ملاحظة أو كوداً لإرساله كملف...' : 'Type or paste notes/code to send as a file...';
  static String get sendAsTxt => _isAr ? 'إرسال كـ .txt' : 'Send as .txt';
  static String get sendAsMd => _isAr ? 'إرسال كـ .md' : 'Send as .md';
  static String get safeSsidGuard => _isAr ? 'حماية شبكة Wi-Fi المنزلية' : 'Safe SSID guard';
  static String get safeSsidGuardDesc => _isAr ? 'إيقاف المهام التلقائية عند مغادرة الشبكة المنزلية' : 'Pause auto tasks when leaving trusted Wi-Fi';
  static String get readOnlySafeMode => _isAr ? 'وضع القراءة فقط (قفل الإعدادات)' : 'Read-only safe mode';
  static String get readOnlySafeModeDesc =>
      _isAr ? 'قفل الاسم والمجلد والمنفذ لمنع التعديل بالخطأ' : 'Lock alias, folder, port & PIN against accidental edits';
  static String get exportChatToFile => _isAr ? 'حفظ المحادثة كملف' : 'Save as .txt / .md';
  static String chatExported(String path) => _isAr ? 'تم حفظ المحادثة في: $path' : 'Chat saved to: $path';
  static String get noMessagesToExport => _isAr ? 'لا توجد رسائل للحفظ' : 'No messages to save';

  // Phase 11: Benchmark, Checksum Verify, Camera, Expiry, Inspector, Blocklist, PDF Report
  static String get lanSpeedTest => _isAr ? 'اختبار سرعة الشبكة' : 'LAN speed test';
  static String get checksumVerifyTitle => _isAr ? 'التحقق من البصمة (SHA-256 / MD5)' : 'Checksum Verification (SHA-256 / MD5)';
  static String get expectedHashHint => _isAr ? 'الصق البصمة المتوقعة للمقارنة...' : 'Paste expected hash to compare...';
  static String get hashMatch => _isAr ? 'متطابق ✓' : 'Match ✓';
  static String get hashMismatch => _isAr ? 'غير متطابق ✗' : 'Mismatch ✗';
  static String get directCameraSnap => _isAr ? 'كاميرا مباشرة' : 'Camera snap';
  static String get autoExpiry => _isAr ? 'مؤقت الحذف التلقائي' : 'Auto-expiry timer';
  static String get expiryNone => _isAr ? 'بدون' : 'None';
  static String get expiry1h => _isAr ? 'ساعة واحدة' : '1 hour';
  static String get expiry24h => _isAr ? '24 ساعة' : '24 hours';
  static String get expiry7d => _isAr ? '7 أيام' : '7 days';
  static String get sessionInspector => _isAr ? 'فاحص الاتصالات النشطة' : 'Active session inspector';
  static String get noActiveSessions => _isAr ? 'لا توجد جلسات نقل نشطة حالياً' : 'No active transfer sessions right now';
  static String get blocklistPatterns => _isAr ? 'قائمة التجاهل (الامتدادات المحجوبة)' : 'Ignore patterns (blocklist)';
  static String get blocklistHint => '.tmp, .part, Thumbs.db';
  static String get exportPdfReport => _isAr ? 'تقرير النقل (PDF)' : 'Export report (PDF)';
  static String reportExported(String path) => _isAr ? 'تم حفظ التقرير في: $path' : 'Report saved: $path';

  // Phase 12: Wake-on-LAN, Perf Strip, vCard, Content Search, Bookmarks, Context Alias, Troubleshooter
  static String get wakeDevice => _isAr ? 'إيقاظ الجهاز (WoL)' : 'Wake device (WoL)';
  static String get wolSent => _isAr ? 'تم إرسال حزمة الإيقاظ (Magic Packet)' : 'Wake-on-LAN packet sent';
  static String get wolInvalidMac => _isAr ? 'عنوان MAC غير صالح' : 'Invalid MAC address';
  static String get performanceStrip => _isAr ? 'شريط الأداء أثناء النقل' : 'Show performance strip';
  static String get shareVcard => _isAr ? 'مشاركة جهة اتصال (.vcf)' : 'Share contact (.vcf)';
  static String get contactNameLabel => _isAr ? 'الاسم' : 'Full name';
  static String get contactPhoneLabel => _isAr ? 'رقم الهاتف' : 'Phone number';
  static String get contactEmailLabel => _isAr ? 'البريد الإلكتروني (اختياري)' : 'Email (optional)';
  static String get searchChatHint => _isAr ? 'ابحث في الرسائل...' : 'Search messages...';
  static String get savedLinks => _isAr ? 'مفضلة الروابط' : 'Saved links';
  static String get noSavedLinks => _isAr ? 'لا توجد روابط محفوظة بعد' : 'No saved links yet';
  static String get saveBookmark => _isAr ? 'حفظ الرابط' : 'Save bookmark';
  static String get bookmarkSaved => _isAr ? 'تم حفظ الرابط في المفضلة' : 'Link saved to bookmarks';
  static String get muteVideoDefault => _isAr ? 'كتم صوت الفيديو افتراضياً' : 'Mute video by default';
  static String get retry => _isAr ? 'إعادة المحاولة' : 'Retry';
  static String get retryFailedOnly => _isAr ? 'إعادة إرسال الفاشل فقط' : 'Retry failed only';
  static String get sendCopiedImage => _isAr ? 'إرسال الصورة المنسوخة' : 'Send copied image';
  static String get checkConnection => _isAr ? 'فحص الاتصال والشبكة' : 'Check connection';
  static String get networkTroubleshooter => _isAr ? 'فاحص الشبكة والاتصال' : 'Network troubleshooter';

  // Phase 13: Quiet Small Files, Target Folder Check, Gallery Grid, Invert Selection, Drafts, Call Pause, Favorites QR, Strict Filename, Pin Chat
  static String get quietSmallFiles => _isAr ? 'كتم إشعارات الملفات الصغيرة (< 500 KB)' : 'Quiet small files (< 500 KB)';
  static String get folderWritable => _isAr ? 'مجلد الحفظ جاهز وقابل للكتابة' : 'Save folder ready & writable';
  static String get folderNotWritable => _isAr ? 'تعذر الكتابة في مجلد الحفظ' : 'Save folder not writable';
  static String get galleryView => _isAr ? 'المعرض' : 'Gallery';
  static String get listView => _isAr ? 'القائمة' : 'List';
  static String get invertSelection => _isAr ? 'عكس التحديد' : 'Invert selection';
  static String get autoPauseOnCall => _isAr ? 'إيقاف مؤقت أثناء المكالمات (Android)' : 'Auto-pause on phone call (Android)';
  static String get favoritesQrTitle => _isAr ? 'تصدير المفضلة عبر QR' : 'Export favorites via QR';
  static String get strictOriginalFilename => _isAr ? 'الحفاظ على حالة أحرف اسم الملف' : 'Strict original filename casing';
  static String get pinChat => _isAr ? 'تثبيت المحادثة' : 'Pin chat';
  static String get unpinChat => _isAr ? 'إلغاء التثبيت' : 'Unpin chat';
  static String get maxPinnedChats => _isAr ? 'يمكن تثبيت 3 محادثات كحد أقصى' : 'Up to 3 chats can be pinned';

  // Phase 14: Wi-Fi Allowlist, Images-to-PDF, Immersive Viewer, Forward, VPN Warning, Ext Filter, Snooze, Diff Viewer
  static String get wifiAllowlistTitle => _isAr ? 'القائمة البيضاء لشبكات Wi-Fi الكبيرة' : 'Wi-Fi allowlist for large transfers';
  static String wifiAllowlistLimit(int mb) => _isAr ? 'الحد الأقصى خارج الشبكات المعتمدة: $mb MB' : 'Limit outside approved Wi-Fi: $mb MB';
  static String get mergeAsPdf => _isAr ? 'دمج كملف PDF' : 'Merge as PDF';
  static String get pdfMergedReady => _isAr ? 'تم دمج الصور في ملف PDF جاهز للإرسال' : 'Images merged into PDF and queued for send';
  static String get pdfMergeFailed => _isAr ? 'تعذر دمج الصور في ملف PDF' : 'Could not merge images into PDF';
  static String get forwardToDevice => _isAr ? 'تحويل لجهاز آخر' : 'Forward';
  static String get forwardedToSendTab => _isAr ? 'تم تجهيز الملف للتحويل في تبويب الإرسال' : 'File added to Send tab for forwarding';
  static String get vpnWarningTitle =>
      _isAr ? 'تم اكتشاف VPN — قد يحجب اكتشاف الأجهزة على الشبكة المحلية' : 'VPN detected — may block LAN device discovery';
  static String get snoozeOneHour => _isAr ? 'كتم الإشعارات لمدة ساعة' : 'Snooze (mute 1 hour)';
  static String get snoozeActive => _isAr ? 'الوضع الصامت نشط' : 'Snooze active';
  static String get compareDiff => _isAr ? 'مقارنة (Diff)' : 'Compare (Diff)';
  static String get filterExcludeHint => _isAr ? 'اضغط على الامتداد لاستبعاده' : 'Tap extension to exclude';

  // Phase 15: Profiles, Quota Guard, Last Screenshot, URL Preview, Auto-Split, HTML Export
  static String get activeProfile => _isAr ? 'الملف الشخصي السريع' : 'Quick profile';
  static String get profileHome => _isAr ? 'المنزل' : 'Home';
  static String get profileUniversity => _isAr ? 'الجامعة' : 'University';
  static String get profileWork => _isAr ? 'العمل' : 'Work';
  static String get folderQuotaGuard => _isAr ? 'حماية مساحة مجلد الحفظ' : 'Folder quota guard';
  static String quotaValueLabel(int gb) => gb <= 0 ? (_isAr ? 'غير محدود' : 'Unlimited') : '$gb GB';
  static String get sendLastScreenshot => _isAr ? 'آخر لقطة شاشة' : 'Last screenshot';
  static String get noScreenshotFound => _isAr ? 'لم يتم العثور على لقطات شاشة' : 'No screenshots found';
  static String get urlPreviewTitle => _isAr ? 'تأكيد فتح الرابط' : 'Confirm external URL';
  static String get openUrlAction => _isAr ? 'فتح الرابط' : 'Open URL';
  static String get autoSplitLargeFiles => _isAr ? 'تقسيم الملفات الكبيرة تلقائياً' : 'Auto-split large files';
  static String get exportChatHtml => _isAr ? 'تصدير الدردشة (HTML)' : 'Export as HTML';
  static String chatHtmlExported(String path) => _isAr ? 'تم تصدير HTML إلى: $path' : 'HTML exported: $path';

  // Phase 16: Anti-Burn-In, Send Presets, Long-Press Cancel, Debug Log Export
  static String get amoledAntiBurnIn => _isAr ? 'حماية شاشة AMOLED من الاحتراق' : 'AMOLED anti-burn-in shift';
  static String get sendPresets => _isAr ? 'قوالب الإرسال السريعة' : 'Send presets';
  static String get noPresetsYet => _isAr ? 'لا توجد قوالب محفوظة بعد' : 'No presets saved yet';
  static String get savePreset => _isAr ? 'حفظ قالب' : 'Save preset';
  static String get presetNameHint => _isAr ? 'اسم القالب...' : 'Preset name...';
  static String get holdToCancel => _isAr ? 'اضغط مطولاً للإلغاء' : 'Hold 1.5s to cancel';
  static String get exportDebugLogs => _isAr ? 'تصدير سجل التشخيص (.log)' : 'Export logs (.log)';
  static String logsExported(String path) => _isAr ? 'تم حفظ السجل في: $path' : 'Logs saved: $path';

  // Phase 17: Anti-Spam, .gitignore, Font Preview, Watermark, USB Tethering
  static String get antiSpamCooldown => _isAr ? 'حماية ضد الإزعاج (تهدئة 10 دقائق)' : 'Anti-spam cooldown (10 min)';
  static String get respectGitignore => _isAr ? 'احترام ملف .gitignore عند إرسال المجلدات' : 'Respect .gitignore on folder send';
  static String get fontPreviewTitle => _isAr ? 'معاينة الخط المباشرة' : 'Live font preview';
  static String get usbTetheringFastPath => _isAr ? 'فحص مسار USB السريع' : 'Check USB tethering fast-path';
  static String get usbInterfaceDetected => _isAr ? 'تم اكتشاف اتصال USB/سلكي سريع' : 'Fast USB/wired interface detected';
  static String get usbInterfaceNotDetected => _isAr ? 'لا يوجد اتصال USB/سلكي نشط' : 'No active USB/wired interface';

  // Phase 18: Move-After-Send, Reset with Backup, Waveform Bubble, Skip Empty Folders, Auto-Sleep, Quick Tips
  static String get moveInsteadOfCopy => _isAr ? 'نقل بدلاً من النسخ (حذف المصدر بعد التأكد)' : 'Move instead of copy (delete after send)';
  static String get moveInsteadOfCopyDesc => _isAr ? 'حذف الملف الأصلي فقط بعد تأكيد استلامه بالكامل' : 'Delete source only after verified delivery';
  static String get skipEmptyFolders => _isAr ? 'تخطي المجلدات الفارغة عند الإرسال' : 'Skip empty folders on send';
  static String get autoSleepAfterTransfer => _isAr ? 'إطفاء الشاشة تلقائياً بعد انتهاء النقل' : 'Auto-sleep screen after transfer';
  static String get resetWithBackup => _isAr ? 'إعادة الضبط (مع نسخة احتياطية)' : 'Reset to defaults (with backup)';
  static String get resetWithBackupTitle => _isAr ? 'إعادة ضبط الإعدادات؟' : 'Reset settings to defaults?';
  static String get resetWithBackupBody =>
      _isAr ? 'سيتم حفظ نسخة احتياطية JSON تلقائياً قبل إعادة ضبط الإعدادات.' : 'A JSON backup will be saved automatically before resetting.';
  static String get resetDone => _isAr ? 'تمت إعادة ضبط الإعدادات وحفظ النسخة الاحتياطية' : 'Settings reset after saving backup';
  static String get tipSend => _isAr ? 'نصيحة: اضغط Ctrl+K لفتح لوحة الأوامر السريعة' : 'Tip: Press Ctrl+K to open the quick command palette';
  static String get tipChat => _isAr ? 'نصيحة: اضغط على أي رسالة لنسخها أو رابط لمعاينته' : 'Tip: Tap any message to copy or URL to preview safely';
  static String get tipHistory =>
      _isAr ? 'نصيحة: اضغط مطولاً أو استخدم أيقونة الدرع لفحص SHA-256' : 'Tip: Use the shield icon to verify SHA-256 / MD5';

  // Phase 19: Reactions, Quote Reply, Typing, Bubble Styles, Markdown
  static String get typingIndicator => _isAr ? 'يكتب الآن...' : 'Typing...';
  static String get replyAction => _isAr ? 'رد' : 'Reply';
  static String get chatReplyAction => _isAr ? 'رد' : 'Reply';
  static String get chatReplyTo => _isAr ? 'الرد على' : 'Replying to';
  static String get chatReplyCancel => _isAr ? 'إلغاء الرد' : 'Cancel reply';
  static String get chatReactionPrompt => _isAr ? 'تفاعل مع الرسالة' : 'React to message';
  static String get chatBubbleStyle => _isAr ? 'شكل فقاعات الدردشة' : 'Chat bubble style';
  static String get styleRounded => _isAr ? 'دائري' : 'Rounded';
  static String get styleSharp => _isAr ? 'حاد' : 'Sharp';
  static String get styleGlass => _isAr ? 'زجاجي (Glass)' : 'Glassmorphism';
  static String get chatGradientSent => _isAr ? 'تدرج لوني للرسائل المرسلة' : 'Gradient sent bubbles';
  static String get chatBackgroundStyle => _isAr ? 'خلفية الدردشة' : 'Chat background';
  static String get bgPlain => _isAr ? 'سادة (AMOLED)' : 'Plain AMOLED';
  static String get bgDotted => _isAr ? 'منقّط' : 'Dotted';
  static String get bgLines => _isAr ? 'خطوط خفيفة' : 'Subtle lines';
  static String get bgGradient => _isAr ? 'تدرج داكن' : 'Soft gradient';

  // Phase 20: Group Chat Rooms, Edit/Unsend, Pinned Messages, Scroll to Bottom
  static String get groupChatRooms => _isAr ? 'غرف الدردشة الجماعية' : 'Group chat rooms';
  static String get createRoom => _isAr ? 'إنشاء غرفة' : 'Create room';
  static String get roomNameHint => _isAr ? 'اسم الغرفة...' : 'Room name...';
  static String get noRoomsYet => _isAr ? 'لا توجد غرف دردشة بعد' : 'No group rooms yet';
  static String get editMessage => _isAr ? 'تعديل' : 'Edit';
  static String get editedLabel => _isAr ? 'مُعدّلة' : 'edited';
  static String get deleteForEveryone => _isAr ? 'حذف للجميع' : 'Delete for everyone';
  static String get pinMessage => _isAr ? 'تثبيت الرسالة' : 'Pin message';
  static String get pinnedMessage => _isAr ? 'رسالة مثبّتة' : 'Pinned';

  // Phase 21: Polls, Mesh Topology, Spoiler, Density, Checklists, Theme Carousel
  static String get createPoll => _isAr ? 'استطلاع رأي' : 'Create poll';
  static String get pollQuestionHint => _isAr ? 'اكتب سؤال الاستطلاع...' : 'Poll question...';
  static String get pollOptionHint => _isAr ? 'خيار' : 'Option';
  static String get meshTopologyTitle => _isAr ? 'خريطة الشبكة (Mesh)' : 'Mesh topology view';
  static String get spoilerLabel => _isAr ? 'إخفاء (Spoiler)' : 'Spoiler';
  static String get tapToRevealSpoiler => _isAr ? 'اضغط لإظهار المحتوى المخفي' : 'Tap to reveal spoiler';
  static String get chatDensity => _isAr ? 'كثافة الدردشة' : 'Chat density';
  static String get densityCozy => _isAr ? 'مريح (Cozy)' : 'Cozy';
  static String get densityCompact => _isAr ? 'مدمج (Compact)' : 'Compact';
  static String get createChecklist => _isAr ? 'قائمة مهام' : 'Shared checklist';
  static String get checklistTitleHint => _isAr ? 'عنوان القائمة...' : 'Checklist title...';
  static String get themeCarouselTitle => _isAr ? 'معاينة السمات والألوان' : 'Theme & style preview';

  // Phase 22: Mini-Chat, Double-Tap Heart, Collapsible Code, Clipboard Chip, Presence, Stats
  static String get miniChatToggle => _isAr ? 'نافذة دردشة عائمة (فوق الكل)' : 'Always-on-top mini chat';
  static String get alwaysOnTopEnabled => _isAr ? 'تم تفعيل وضع النافذة فوق الكل' : 'Always-on-top enabled';
  static String get alwaysOnTopDisabled => _isAr ? 'تم تعطيل وضع النافذة فوق الكل' : 'Always-on-top disabled';
  static String get showFullCode => _isAr ? 'عرض الكود بالكامل' : 'Show full code';
  static String get collapseCode => _isAr ? 'طي الكود' : 'Collapse code';
  static String get pasteAndSendSuggestion => _isAr ? 'لصق وإرسال الحافظة؟' : 'Paste & Send?';
  static String get chatStatsTitle => _isAr ? 'إحصائيات الدردشة' : 'Chat stats';
  static String get totalMessagesLabel => _isAr ? 'الرسائل' : 'Messages';
  static String get imagesLabel => _isAr ? 'الصور' : 'Images';
  static String get filesLabel => _isAr ? 'الملفات' : 'Files';
  static String get topPeerLabel => _isAr ? 'أكثر جهاز تفاعلاً' : 'Top peer';
  static String get queuedOffline => _isAr ? 'بالانتظار (غير متصل)' : 'Queued (offline)';

  // Phase 23: Activity Center, UI Scale, Storage Breakdown, Dashboard, Privacy Blur, Diagnostics Footer
  static String get activityCenter => _isAr ? 'مركز النشاط' : 'Activity center';
  static String get noActivityYet => _isAr ? 'لا توجد أحداث بعد' : 'No activity recorded yet';
  static String get globalUiScale => _isAr ? 'حجم واجهة التطبيق' : 'Global UI scale';
  static String get storageBreakdown => _isAr ? 'تحليل مساحة التخزين' : 'Storage breakdown';
  static String get transferDashboard => _isAr ? 'لوحة إحصائيات النقل' : 'Global transfer dashboard';
  static String get topCategoryLabel => _isAr ? 'الفئة الأكثر نقلاً' : 'Top category';
  static String get blurInRecents => _isAr ? 'تمويه التطبيق في شاشة التطبيقات الأخيرة' : 'Blur in Recents / switcher';
  static String get diagnosticsFooterLabel => _isAr ? 'معلومات التشخيص (اضغط للنسخ)' : 'Diagnostics (tap to copy)';
  static String get diagnosticsCopied => _isAr ? 'تم نسخ معلومات التشخيص' : 'Diagnostics copied';

  // Phase 24: Panic Stop All, Alternate Icons, Safe Undo
  static String get panicStopAll => _isAr ? 'إيقاف الكل فوراً (Stop All)' : 'Stop All (Panic)';
  static String get panicStoppedMsg => _isAr ? 'تم إيقاف المهام التلقائية والخادم مؤقتاً' : 'Auto tasks and background services halted';
  static String get alternateAppIcon => _isAr ? 'أيقونة التطبيق (Android)' : 'App icon style (Android)';
  static String get iconDefault => _isAr ? 'افتراضي' : 'Default';
  static String get iconAmoled => _isAr ? 'AMOLED أسود' : 'AMOLED Black';
  static String get iconNeon => _isAr ? 'نيون' : 'Neon Outline';
  static String get iconMinimal => _isAr ? 'بسيط' : 'Minimal';
  static String get undoAction => _isAr ? 'تراجع' : 'Undo';

  // Phase 25: Scheduled AMOLED, RAM-Only Mode, Low Battery Stop, Offline FAQ
  static String get scheduledAmoled => _isAr ? 'وضع AMOLED المجدول' : 'Scheduled AMOLED mode';
  static String get ramOnlyMode => _isAr ? 'استلام مؤقت في الذاكرة فقط (RAM)' : 'RAM-only quick transfer';
  static String get ramOnlyModeDesc => _isAr ? 'عدم الحفظ الدائم للملفات المؤقتة ومسحها عند الإغلاق' : 'No permanent disk write; cleared on exit';
  static String get lowBatterySafetyStop => _isAr ? 'إيقاف الأمان عند انخفاض البطارية (< 10%)' : 'Low battery safety stop (< 10%)';
  static String get offlineFaqTitle => _isAr ? 'الدليل السريع والأسئلة الشائعة' : 'Offline FAQ & guide';

  // Phase 26: Conflict Suffix, Thermal Guard, Firewall Helper, Timestamp Format, Secure Wipe, Shortcuts Sheet
  static String get conflictSuffixLabel => _isAr ? 'نمط إعادة التسمية التلقائي' : 'Conflict suffix style';
  static String get suffixNumber => _isAr ? 'رقم (\u2066file (2).pdf\u2069)' : 'Number (file (2).pdf)';
  static String get suffixDate => _isAr ? 'تاريخ (\u2066file_YYYY-MM-DD.pdf\u2069)' : 'Date (file_YYYY-MM-DD.pdf)';
  static String get thermalGuardLabel => _isAr ? 'حماية الحرارة (Android)' : 'Thermal guard (Android)';
  static String get fixFirewall => _isAr ? 'إصلاح جدار الحماية (منفذ 53317)' : 'Fix firewall (port 53317)';
  static String get firewallApplied => _isAr ? 'تم إرسال طلب إضافة قواعد جدار الحماية' : 'Firewall rule command completed';
  static String get firewallFailed => _isAr ? 'تعذر تعديل جدار الحماية — شغّل التطبيق كمسؤول' : 'Could not update firewall (run as Admin)';
  static String get timestampFormatLabel => _isAr ? 'تنسيق الوقت' : 'Timestamp format';
  static String get tsExact24 => '24h';
  static String get tsExact12 => '12h';
  static String get tsRelative => _isAr ? 'نسبي (منذ 5 د)' : 'Relative';
  static String get secureWipeLabel => _isAr ? 'مسح آمن للملفات المؤقتة المشفرة' : 'Secure wipe temp files';
  static String get shortcutsCheatSheet => _isAr ? 'اختصارات لوحة المفاتيح' : 'Keyboard shortcuts';

  // Phase 27: Daily Data Counter, Duplicate Scanner, Alert Tone, Start Minimized
  static String get dailyDataCounter => _isAr ? 'عداد بيانات اليوم' : 'Today LAN data';
  static String dailyDataSummary(String sent, String recv) => _isAr ? 'اليوم: مُرسل $sent — مُستلم $recv' : 'Today: Sent $sent — Received $recv';
  static String get duplicateScanner => _isAr ? 'فاحص الملفات المكررة' : 'Duplicate file scanner';
  static String get noDuplicatesFound => _isAr ? 'لا توجد ملفات مكررة' : 'No duplicate files found';
  static String get cleanDuplicates => _isAr ? 'حذف المكررات' : 'Clean duplicates';
  static String duplicatesCleaned(int count) => _isAr ? 'تم حذف $count ملف مكرر' : 'Removed $count duplicate file(s)';
  static String get alertToneLabel => _isAr ? 'نغمة اكتمال النقل' : 'Completion alert tone';
  static String get startMinimizedTray => _isAr ? 'بدء التشغيل مصغراً في شريط النظام (Windows)' : 'Start minimized to tray (Windows)';

  // Phase 28: Stale Peers, Encrypted QR, Save .url Shortcut, Post-Receive Hook
  static String get autoHideStalePeers => _isAr ? 'إخفاء الأجهزة الخاملة تلقائياً' : 'Auto-hide stale peers';
  static String get encryptedQrTitle => _isAr ? 'رمز QR لنص مشفر' : 'Encrypted text QR';
  static String get textToEncryptHint => _isAr ? 'اكتب النص أو الملاحظة...' : 'Text or note to encrypt...';
  static String get passphraseHint => _isAr ? 'كلمة المرور...' : 'Passphrase...';
  static String get generateQrAction => _isAr ? 'توليد QR' : 'Generate QR';
  static String get saveUrlShortcut => _isAr ? 'حفظ كاختصار (.url)' : 'Save as .url shortcut';

  // Phase 29: Arrival Clock, Hide Extensions, Archive Check, Starred, Ephemeral Transfer
  static String finishesAt(String clock) => _isAr ? 'ينتهي الساعة $clock' : 'Finishes at $clock';
  static String get hideFileExtensions => _isAr ? 'إخفاء امتدادات الملفات في العرض' : 'Hide file extensions in lists';
  static String get ephemeralTransfer => _isAr ? 'نقل مؤقت (دون تسجيل في السجل)' : 'Ephemeral transfer (no history)';
  static String get saveACopy => _isAr ? 'حفظ نسخة في مجلد...' : 'Save a copy...';
  static String get starredFilter => _isAr ? 'المميزة بنجمة' : 'Starred';

  // Phase 30: VeSec Rebrand (Velocity + Security)
  static String get vesecBrand => 'VeSec';
  static String get vesecSubtitle => _isAr ? 'السرعة • الأمان' : 'Velocity • Security';
  static String get vesecVersion => 'v1.0.0';
  static String get vesecRepoUrl => 'https://github.com/Omar-Hedaya/VeSec';
  static String get vesecReleasesUrl => 'https://github.com/Omar-Hedaya/VeSec/releases/latest';
  static String get vesecWebsiteUrl => 'https://omar-hedaya.github.io/VeSec/';
  static String get copyBuildInfo => _isAr ? 'نسخ معلومات الإصدار' : 'Copy build info';
  static String get buildInfoCopied => _isAr ? 'تم نسخ معلومات الإصدار' : 'Build info copied';
  static String get shareVesec => _isAr ? 'مشاركة VeSec (QR)' : 'Share VeSec (QR)';
  static String get shareVesecHint => _isAr ? 'امسح الرمز لتنزيل VeSec من GitHub Releases' : 'Scan to download VeSec from GitHub Releases';
  static String get onboardingTitle1 => _isAr ? 'سرعة فائقة على الشبكة المحلية' : 'Instant LAN Velocity';
  static String get onboardingDesc1 => _isAr
      ? 'نقل الملفات بدون إنترنت وبسرعة Wi-Fi كاملة مع توافق تام على منفذ 53317.'
      : 'Offline transfers at full LAN speed, compatible on port 53317.';
  static String get onboardingTitle2 => _isAr ? 'دردشة محلية وتشفير قوي' : 'Local Chat & Security';
  static String get onboardingDesc2 =>
      _isAr ? 'غرف دردشة جماعية، ملاحظات مشفرة بكلمة مرور، والتحقق من بصمة SHA-256.' : 'Group chat rooms, encrypted notes, and SHA-256 verification.';
  static String get onboardingTitle3 => _isAr ? 'تصميم AMOLED لكل الأجهزة' : 'AMOLED Cross-Platform';
  static String get onboardingDesc3 =>
      _isAr ? 'واجهة سوداء نقية لـ Android و Windows مع دعم كامل للعربية.' : 'Pure black AMOLED interface for Android & Windows with full RTL.';
  static String get getStarted => _isAr ? 'ابدأ الآن' : 'Get started';
  static String get showOnboarding => _isAr ? 'جولة التعريف' : 'Intro tour';
  static String get previewConflictSuffix => _isAr ? 'معاينة التسمية التلقائية' : 'Preview conflict suffix';
  static String get bandwidthOverview => _isAr ? 'إحصائيات استهلاك الأجهزة' : 'Per-device bandwidth stats';
  static String get bandwidthOverviewEmpty => _isAr ? 'لا توجد بيانات نقل مسجلة بعد' : 'No tracked device transfers yet';
  static String get extractZipFile => _isAr ? 'فك ضغط ملف ZIP' : 'Extract a ZIP archive';
  static String get checkRecentDuplicate => _isAr ? 'فحص أحدث ملف مكرر (24 ساعة)' : 'Check latest file for duplicates (24h)';
  static String get noRecentDuplicate => _isAr ? 'لا توجد تكرارات خلال آخر 24 ساعة' : 'No duplicate found in last 24h';
  static String recentDuplicateFound(String name) => _isAr ? 'تم العثور على تكرار: $name' : 'Recent duplicate found: $name';
  static String zipExtractedTo(String path) => _isAr ? 'تم فك الضغط إلى: $path' : 'Extracted to: $path';
  static String get zipExtractFailed => _isAr ? 'تعذر فك ضغط الملف' : 'Failed to extract ZIP archive';
  static String get typingNow => _isAr ? 'يكتب الآن...' : 'Typing...';
  static String get liveSpeedGraph => _isAr ? 'السرعة المباشرة' : 'Live speed';

  // Settings Guide Card
  static String get settingsGuideTitle => _isAr ? 'دليل شرح الإعدادات' : 'Settings guide & explanations';
  static String get settingsGuideSubtitle => _isAr ? 'اضغط لعرض شرح مفصل ومتى تفعّل كل خيار' : 'Tap to view what each option does and caveats';
  static String get guideSecGeneral => _isAr ? 'عام والواجهة' : 'General & UI';
  static String get guideSecReceive => _isAr ? 'الاستقبال والتخزين' : 'Receive & Storage';
  static String get guideSecSend => _isAr ? 'الإرسال والخصوصية' : 'Send & Privacy';
  static String get guideSecNetwork => _isAr ? 'الشبكة والأمان' : 'Network & Security';
  static String get guideSecChat => _isAr ? 'الدردشة والإضافات' : 'Chat & Extras';

  // Core Settings Tab subtitles (General / Receive / Send / Network / Other)
  static String get descBrightness => _isAr ? 'الوضع الفاتح أو الداكن أو تلقائي حسب النظام' : 'Light, dark, or follow system appearance';
  static String get descColor => _isAr ? 'نمط الألوان وخلفية AMOLED السوداء النقية' : 'Color palette and pure black AMOLED mode';
  static String get descLanguage => _isAr ? 'لغة واجهة التطبيق' : 'App interface display language';
  static String get descAlwaysOnTop => _isAr ? 'إبقاء النافذة فوق التطبيقات الأخرى' : 'Keep window floating above other apps';
  static String get descSaveWindowPlacement => _isAr ? 'حفظ موقع وحجم النافذة عند الإغلاق' : 'Remember window size and position on exit';
  static String get descMinimizeToTray => _isAr ? 'تصغير التطبيق إلى شريط المهام بالخلفية' : 'Hide window to system tray instead of quitting';
  static String get descLaunchAtStartup => _isAr ? 'تشغيل VeSec تلقائياً مع النظام' : 'Start VeSec automatically on system login';
  static String get descLaunchMinimized => _isAr ? 'بدء التطبيق مصغراً في شريط المهام' : 'Start hidden in the system tray at login';
  static String get descShowInContextMenu => _isAr ? 'إضافة إرسال عبر VeSec لقائمة الزر الأيمن' : 'Add Send via VeSec to Explorer context menu';
  static String get descAnimations => _isAr ? 'تفعيل أو إيقاف حركات الانتقال' : 'Enable or disable UI transition animations';
  static String get descHaptics => _isAr ? 'اهتزاز خفيف عند الأزرار والإشعارات' : 'Subtle vibration feedback on actions';
  static String get descFontFamily => _isAr ? 'الخط العربي المستخدم في الواجهة دون إنترنت' : 'Offline Arabic font family for the UI';
  static String get descDefaultStartTab => _isAr ? 'التبويب المفتوح عند تشغيل التطبيق' : 'Tab shown when launching the app';
  static String get descBackupRestore => _isAr ? 'تصدير أو استيراد الإعدادات كملف JSON' : 'Export or restore preferences as JSON';
  static String get descBatteryOpt => _isAr ? 'يمنع النظام من إيقاف النقل بالخلفية' : 'Prevents OS from killing background transfers';
  static String get descQuickSave => _isAr ? 'قبول وحفظ الملفات تلقائياً من أي جهاز' : 'Auto-accept incoming files from any device';
  static String get descQuickSaveFavorites => _isAr ? 'قبول تلقائي من الأجهزة المفضلة فقط' : 'Auto-accept only from trusted favorites';
  static String get descRequirePin => _isAr ? 'طلب رمز PIN قبل استقبال أي ملف' : 'Require a PIN before accepting transfers';
  static String get descSortSubfolders => _isAr
      ? 'Images, Videos, Audio, Docs, Archives, App, Other داخل مجلد VeSec'
      : 'Into Images, Videos, Audio, Docs, Archives, App, Other inside VeSec';
  static String get descWarnAutoAcceptApk => _isAr ? 'سؤال للتأكيد قبل حفظ ملفات APK تلقائياً' : 'Prompt before auto-accepting APK files';
  static String get descIncomingSound => _isAr ? 'صوت التنبيه عند وصول طلب استلام جديد' : 'Alert sound for new incoming requests';
  static String get descCompleteSound => _isAr ? 'صوت التنبيه عند اكتمال عملية النقل' : 'Alert sound when a transfer completes';
  static String get descAutoCopyText => _isAr ? 'نسخ النصوص الواردة من المفضلة تلقائياً' : 'Copy text from favorite devices automatically';
  static String get descAutoOpenUrls => _isAr ? 'فتح الروابط الواردة من المفضلة بالمتصفح' : 'Open URLs from favorites in browser';
  static String get descNotificationPrivacy => _isAr ? 'إخفاء اسم المرسل والملفات في الإشعار' : 'Hide sender and file names in notification';
  static String get descDuplicateStrategy =>
      _isAr ? 'إعادة التسمية أو الاستبدال أو التخطي أو السؤال' : 'Rename, overwrite, skip, or ask on collision';
  static String get descAutoStopServer => _isAr ? 'إيقاف الخادم تلقائياً بعد مدة خمول' : 'Stop receive server after idle timeout';
  static String get descReceiveOnce => _isAr ? 'إيقاف الاستقبال تلقائياً بعد استلام ناجح' : 'Stop server automatically after one transfer';
  static String get descDestination => _isAr ? 'المجلد الافتراضي لحفظ الملفات المستلمة' : 'Default folder for saved incoming files';
  static String get descSaveToGallery => _isAr ? 'حفظ الصور والفيديوهات في المعرض تلقائياً' : 'Save received media directly to gallery';
  static String get descAutoFinish => _isAr ? 'إغلاق شاشة التقدم تلقائياً عند الانتهاء' : 'Close progress screen automatically on finish';
  static String get descSaveToHistory => _isAr ? 'تسجيل الملفات المستلمة في قائمة السجل' : 'Record received files in History';
  static String get descVerifyChecksums => _isAr ? 'التحقق من سلامة الملفات ببصمة SHA-256' : 'Verify incoming file SHA-256 integrity';
  static String get descStripExif => _isAr ? 'حذف الموقع ومعلومات الكاميرا قبل الإرسال' : 'Remove GPS and camera metadata before sending';
  static String get descConvertImages => _isAr ? 'تحويل HEIC/WebP إلى JPG للتوافق' : 'Convert HEIC/WebP images to JPG on send';
  static String get descAutoZip => _isAr ? 'ضغط المجلد في ملف ZIP مؤقت لتسريع النقل' : 'Zip folders temporarily for faster transfer';
  static String get descMaxConcurrent => _isAr ? 'عدد الملفات المرسلة في نفس الوقت' : 'Simultaneous outgoing file transfers limit';
  static String get descSkipChecksumLarge => _isAr ? 'توفير الوقت والبطارية للملفات الأكبر من 1GB' : 'Saves time and battery on files > 1 GB';
  static String get descMaxSpeed => _isAr ? 'تقييد سرعة الإرسال لحماية الشبكة المنزلية' : 'Cap upload speed to avoid saturating Wi-Fi';
  static String get descShareLinkAutoAccept => _isAr ? 'قبول تنزيلات المتصفح تلقائياً بدون موافقة' : 'Auto-accept browser download requests';
  static String get descCreateChecksums => _isAr ? 'حساب SHA-256 للملفات قبل الإرسال' : 'Compute SHA-256 hashes before sending';
  static String get descForceIpv4 => _isAr ? 'تجنب تعليق الاتصال في شبكات IPv6' : 'Prefer IPv4 to avoid IPv6 router hangs';
  static String get descServerControls => _isAr ? 'تشغيل أو إعادة تشغيل أو إيقاف خادم الاستقبال' : 'Start, restart, or stop the receive server';
  static String get descAlias => _isAr ? 'اسم جهازك الظاهر للأجهزة القريبة' : 'Device name visible to nearby peers';
  static String get descDeviceType => _isAr ? 'أيقونة نوع الجهاز الظاهرة للآخرين' : 'Device icon shown to nearby peers';
  static String get descDeviceModel => _isAr ? 'طراز الجهاز المرسل أثناء التعريف' : 'Model label shared during discovery';
  static String get descPort => _isAr ? 'منفذ الشبكة المحلية (الافتراضي 53317)' : 'Local network port (default 53317)';
  static String get descNetworkFilter => _isAr ? 'تحديد واجهات الشبكة المسموح بها' : 'Allow or block specific network interfaces';
  static String get descDiscoveryTimeout => _isAr ? 'مهلة البحث عن الأجهزة بالملي ثانية' : 'Peer discovery timeout in milliseconds';
  static String get descEncryption => _isAr ? 'تشفير النقل عبر HTTPS وبصمة شهادة' : 'Encrypt LAN transfers with TLS/HTTPS';
  static String get descMulticastGroup => _isAr ? 'عنوان UDP لاكتشاف الأجهزة تلقائياً' : 'UDP multicast address for peer discovery';
  static String get descAbout => _isAr ? 'الإصدار والرابط ومعلومات البناء' : 'Version, GitHub link, and build info';
  static String get aboutVesec => _isAr ? 'عن VeSec' : 'About VeSec';
  static String get vesecWebsiteLabel => _isAr ? 'الموقع الرسمي' : 'Official Website';
  static String get descWebsite => _isAr ? 'زيارة الموقع الرسمي لـ VeSec' : 'Visit the official VeSec website';
  static String get vesecRepoLabel => _isAr ? 'مستودع VeSec (GitHub)' : 'VeSec GitHub';
  static String get descSupport => _isAr ? 'مستودع VeSec الرسمي على GitHub' : 'Official VeSec repository on GitHub';
  static String get descPrivacyPolicy => _isAr ? 'عرض سياسة الخصوصية على الويب' : 'View the privacy policy in your browser';
  static String get descTermsOfUse => _isAr ? 'عرض شروط الاستخدام' : 'View terms of use in your browser';

  // SettingsModExtrasSection subtitles
  static String get subCheckForUpdates => _isAr ? 'التحقق من أحدث إصدار على GitHub' : 'Check latest VeSec release on GitHub';
  static String get subImageCompression =>
      _isAr ? 'تقليل حجم الصور أثناء الإرسال دون تعديل الأصل' : 'Compress outgoing images without touching originals';
  static String get subBlurThumbnails => _isAr ? 'تمويه المعاينة في نافذة القبول للخصوصية' : 'Blur media previews in incoming dialog';
  static String get subDeviceGroups => _isAr ? 'إدارة مجموعات الأجهزة للإرسال الجماعي' : 'Manage named peer groups for batch send';
  static String get subPreserveTimestamps => _isAr ? 'الاحتفاظ بتاريخ التعديل الأصلي للملف' : 'Keep original file modified date if supported';
  static String get subAutoStartOnBoot => _isAr ? 'تشغيل الخدمة تلقائياً عند بدء الجهاز' : 'Launch receive service automatically at boot';
  static String get subAutoExtractZip => _isAr ? 'فك ضغط ملفات ZIP الواردة تلقائياً في مجلد' : 'Auto-extract incoming ZIPs into a subfolder';
  static String get subDeleteZipAfterExtract => _isAr ? 'حذف ملف ZIP الأصلي بعد نجاح الاستخراج' : 'Remove source ZIP after successful extract';
  static String get subStartupTab => _isAr ? 'التبويب الذي يظهر فور فتح التطبيق' : 'Initial tab opened on launch';
  static String get subSessionInspector => _isAr ? 'عرض الجلسات النشطة وحظر الأجهزة المجهولة' : 'Inspect active peers or block unknown ones';
  static String get subExportPdfReport => _isAr ? 'إنشاء تقرير PDF ملخص لعمليات النقل' : 'Generate a PDF summary of recent transfers';
  static String get subCheckConnection => _isAr ? 'فحص Wi-Fi والمنفذ 53317 والصلاحيات' : 'Test Wi-Fi, port 53317, and permissions';
  static String get subPerfStrip => _isAr ? 'إظهار شريط الذاكرة والمخزن المؤقت بالنقل' : 'Show memory & buffer strip during transfers';
  static String get subMuteVideoDefault => _isAr ? 'بدء تشغيل الفيديو كتم الصوت داخل المشغل' : 'Start inline video previews muted';
  static String get subQuietSmallFiles => _isAr ? 'كتم التنبيه للملفات الصغيرة جداً' : 'Silence alerts for tiny incoming files';
  static String get subAutoPauseOnCall => _isAr ? 'إيقاف النقل مؤقتاً أثناء المكالمات الهاتفية' : 'Pause active transfers during phone calls';
  static String get subStrictFilename => _isAr ? 'منع تعديل الأحرف في أسماء الملفات الأصلية' : 'Keep original filenames with minimal changes';
  static String get subActiveProfile => _isAr ? 'التبديل السريع بين وضع المنزل والجامعة والعمل' : 'Quickly switch Home, University, or Work presets';
  static String get subFolderQuota => _isAr ? 'تنبيه عند تجاوز مجلد الحفظ للحجم المحدد' : 'Warn when save folder exceeds size limit';
  static String get subAutoSplit => _isAr ? 'تقسيم الملفات الكبيرة جداً إلى أجزاء أصغر' : 'Split huge files into parts for weak Wi-Fi';
  static String get subAmoledAntiBurnIn => _isAr ? 'تحريك خفيف للعناصر لحماية شاشة OLED' : 'Subtly shift static UI to protect OLED screens';
  static String get subExportDebugLogs => _isAr ? 'حفظ سجل تشخيص الشبكة كملف .log' : 'Save network diagnostics to a .log file';
  static String get subAntiSpam => _isAr ? 'فترة تهدئة لمنع إغراق الطلبات من نفس الجهاز' : 'Cooldown period against repeated peer spam';
  static String get subRespectGitignore =>
      _isAr ? 'تجاهل الملفات المستثناة في .gitignore عند الإرسال' : 'Skip .gitignore entries when sending folders';
  static String get subUsbTethering => _isAr ? 'اكتشاف واجهات USB السريعة للنقل المباشر' : 'Detect high-speed USB tethering interfaces';
  static String get subSkipEmptyFolders => _isAr ? 'استبعاد المجلدات الفارغة عند إرسال شجرة ملفات' : 'Exclude empty subdirectories on folder send';
  static String get subAutoSleep => _isAr ? 'السماح بإطفاء الشاشة بعد دقيقتين من الانتهاء' : 'Allow screen sleep 2 min after transfer';
  static String get subResetWithBackup => _isAr ? 'نسخ احتياطي JSON قبل استعادة الإعدادات' : 'Creates a JSON backup before resetting';
  static String get subGroupChatRooms => _isAr ? 'إنشاء وإدارة غرف الدردشة المحلية الجماعية' : 'Create and manage local LAN group rooms';
  static String get subMeshTopology => _isAr ? 'رسم تفاعلي للأجهزة المتصلة على الشبكة' : 'Visual graph of connected LAN peers';
  static String get subChatGradient => _isAr ? 'تدرج لوني لفقاعات الرسائل المرسلة' : 'Apply subtle gradient to sent chat bubbles';
  static String get subChatBackground => _isAr ? 'نمط خلفية شاشة الدردشة (سادة، منقط، إلخ)' : 'Chat wallpaper style (plain, dotted, etc.)';
  static String get subChatDensity => _isAr ? 'اختيار المسافات المريحة أو المدمجة بالمحادثة' : 'Choose cozy or compact message spacing';
  static String get subActivityCenter => _isAr ? 'سجل موحد لأحداث الشبكة والنقل والتنبيهات' : 'Unified feed of transfers and LAN events';
  static String get subGlobalUiScale => _isAr ? 'تكبير أو تصغير حجم الواجهة والخطوط' : 'Scale app UI density (85% to 130%)';
  static String get subStorageBreakdown => _isAr ? 'تحليل المساحة حسب الصور والفيديو والمستندات' : 'View disk usage by media category';
  static String get subTransferDashboard => _isAr ? 'إحصائيات شاملة لحجم النقل والسرعة' : 'Lifetime bytes, files, and category stats';
  static String get subBlurInRecents => _isAr ? 'تمويه التطبيق في قائمة المهام لحماية الخصوصية' : 'Obscure app preview in task switcher';
  static String get subAlternateIcon => _isAr ? 'تغيير شكل أيقونة التطبيق على الشاشة الرئيسية' : 'Choose launcher icon style (Android)';
  static String get subScheduledAmoled => _isAr ? 'تفعيل الوضع الأسود النقي ليلاً تلقائياً' : 'Auto-switch to pure black AMOLED at night';
  static String get subOfflineFaq => _isAr ? 'إرشادات سريعة لحل مشاكل الاكتشاف والنقل' : 'Quick offline guide for troubleshooting';
  static String get subConflictSuffix => _isAr ? 'إضافة رقم (2) أو تاريخ عند تكرار الاسم' : 'Append (2) or YYYY-MM-DD on name collision';
  static String get subTimestampFormat => _isAr ? 'عرض الوقت نسبياً أو بصيغة 12 أو 24 ساعة' : 'Relative, 12-hour, or 24-hour timestamps';
  static String get subThermalGuard => _isAr ? 'تخفيف الضغط تلقائياً عند ارتفاع حرارة الهاتف' : 'Throttle load if phone gets warm';
  static String get subSecureWipe => _isAr ? 'مسح الملفات المؤقتة الحساسة بالكتابة فوقها' : 'Overwrite sensitive temp files before delete';
  static String get subFixFirewall => _isAr ? 'إضافة قواعد جدار الحماية للمنفذ 53317' : 'Add TCP/UDP allow rules for port 53317';
  static String get subShortcutsCheatSheet => _isAr ? 'عرض جميع اختصارات لوحة المفاتيح المدعومة' : 'List all supported keyboard shortcuts';
  static String get subDuplicateScanner => _isAr ? 'البحث عن الملفات المكررة داخل مجلد الحفظ' : 'Scan save folder for identical duplicates';
  static String get subAlertTone => _isAr ? 'اختيار نغمة مميزة عند انتهاء النقل' : 'Choose completion alert tone';
  static String get subStartMinimizedTray => _isAr ? 'بدء التشغيل صامتاً داخل شريط المهام' : 'Start silently minimized to Windows tray';
  static String get subEncryptedQr => _isAr ? 'إنشاء رمز QR لنص مشفر بكلمة مرور AES' : 'Create passphrase-encrypted AES text QR';
  static String get subAutoHideStale => _isAr ? 'إخفاء الأجهزة غير النشطة لتنظيم الرادار' : 'Collapse inactive peers after timeout';
  static String get subHideExtensions => _isAr ? 'عرض أسماء الملفات بدون الامتدادات' : 'Display filenames without extensions';
  static String get subEphemeralTransfer => _isAr ? 'استقبال ملفات مؤقتة تُحذف تلقائياً لاحقاً' : 'Mark temp transfers for auto-cleanup';
  static String get subPreviewConflictSuffix => _isAr ? 'تجربة شكل الاسم الجديد عند التكرار' : 'Preview how renamed duplicate files look';
  static String get subBandwidthOverview => _isAr ? 'عرض إجمالي الإرسال والاستقبال لكل جهاز' : 'View cumulative bytes per paired device';
  static String get subExtractZipFile => _isAr ? 'اختيار ملف ZIP وفك ضغطه في مجلد مجاور' : 'Pick a ZIP archive and extract it now';
  static String get subCheckRecentDuplicate => _isAr ? 'مقارنة آخر ملف مستلم بسجل آخر 24 ساعة' : 'Check latest entry against last 24h history';
  static String get subPanicStopAll => _isAr ? 'إيقاف فوري للخادم والمراقبة والتنبيهات المؤقتة' : 'Immediately stop watch folder and snooze';

  // Quick-send tools & offline chat outbox
  static String get quickSendTools => _isAr ? 'أدوات الإرسال السريعة' : 'Quick-send tools';
  static String get msgQueuedWaitingPeer =>
      _isAr ? 'في الانتظار — سيتم الإرسال تلقائياً عند اتصال الجهاز' : 'Queued — will send automatically when peer reconnects';
  static String pendingOutboxCount(int n) => _isAr ? '$n بالانتظار' : '$n pending';
  static String get retryPendingNow => _isAr ? 'إرسال الآن' : 'Send now';
  static String get cancelPending => _isAr ? 'إلغاء الانتظار' : 'Cancel queued';
  static String get outboxFlushing => _isAr ? 'جارٍ إرسال الرسائل المنتظرة...' : 'Delivering queued messages...';
  static String get queuedBadge => _isAr ? 'بالانتظار' : 'Queued';
  static String get sendFailedBadge => _isAr ? 'فشل الإرسال' : 'Failed';
  static String get outboxLimitReached => _isAr
      ? 'تم بلوغ حد قائمة الانتظار (100 عنصر أو 250 ميجابايت) — احذف أو أرسل بعض العناصر أولاً'
      : 'Outbox limit reached (100 items or 250 MB) — send or cancel queued items first';
  static String get outboxClearAll => _isAr ? 'إلغاء الكل' : 'Clear all';

  // Profile & Peer Avatars + Drag & Drop
  static String get profileAvatar => _isAr ? 'صورة الملف الشخصي' : 'Profile avatar';
  static String get subProfileAvatar => _isAr ? 'تُضغط وتُعرض في بطاقة الاستلام والدردشة' : 'Compressed and shown in Receive & Chat';
  static String get changeAvatar => _isAr ? 'تغيير الصورة' : 'Change';
  static String get removeAvatar => _isAr ? 'إزالة' : 'Remove';
  static String get avatarUpdated => _isAr ? 'تم تحديث الصورة بنجاح' : 'Avatar updated';
  static String get avatarInvalidImage => _isAr ? 'تعذر قراءة الصورة — اختر ملف صورة صالح' : 'Could not decode image — choose a valid image file';
  static String get dropFilesInChatHint => _isAr ? 'أفلت الملفات أو المجلدات لإرسالها في المحادثة' : 'Drop files or folders to send in this chat';
  static String get dropImageForAvatarHint => _isAr ? 'أفلت صورة هنا لتعيينها' : 'Drop an image here to set avatar';
  static String dropSentToChat(int count) => _isAr ? 'تمت إضافة $count عنصر إلى المحادثة' : 'Added $count item(s) to chat';
  static String get modExtrasSectionTitle => _isAr ? 'أدوات وميزات VeSec المتقدمة' : 'VeSec Extras & Power Tools';
  static String get modExtrasSectionSub => _isAr
      ? 'مزامنة الحافظة، ساعات الهدوء، المجلد المشارك، ضغط الصور، التحديثات والمزيد'
      : 'Clipboard sync, quiet hours, shared folder, compression, updates & more';

  // WhatsApp-style attachment sheet
  static String get attachGallery => _isAr ? 'المعرض' : 'Gallery';
  static String get attachCamera => _isAr ? 'الكاميرا' : 'Camera';
  static String get attachDocument => _isAr ? 'مستند' : 'Document';
  static String get attachContact => _isAr ? 'جهة اتصال' : 'Contact';
  static String get attachPoll => _isAr ? 'استطلاع' : 'Poll';
  static String get attachEvent => _isAr ? 'مناسبة' : 'Event';
  static String get attachLocation => _isAr ? 'الموقع' : 'Location';
  static String get eventTitleHint => _isAr ? 'عنوان المناسبة' : 'Event title';
  static String get eventDateHint => _isAr ? 'التاريخ والوقت (مثال: الجمعة 8 م)' : 'Date & time (e.g. Fri 8 PM)';
  static String get eventNoteHint => _isAr ? 'ملاحظات أو مكان (اختياري)' : 'Notes or venue (optional)';
  static String get locationLabelHint => _isAr ? 'اسم المكان (اختياري)' : 'Place name (optional)';
  static String get locationLinkHint => _isAr ? 'رابط خرائط أو إحداثيات (lat, lng)' : 'Maps link or coordinates (lat, lng)';

  // Peer Invite Link / QR
  static String get addPeerInvite => _isAr ? 'إضافة جهاز / رابط دعوة' : 'Add Peer / Invite';
  static String get myInviteTab => _isAr ? 'دعوتي (QR)' : 'My Invite (QR)';
  static String get joinPeerTab => _isAr ? 'إضافة جهاز' : 'Add Peer';
  static String get pasteInviteHint => _isAr ? 'ألصق رابط vesec://pair أو IP:Port' : 'Paste vesec://pair link or IP:Port';
  static String get inviteAliasHint => _isAr ? 'اسم الجهاز (اختياري)' : 'Device alias (optional)';
  static String get inviteOfflineNote =>
      _isAr ? 'الاقتران المحلي يعمل بدون إنترنت أو حسابات. يدعم ربط الشبكة مباشرة.' : 'Local LAN pairing works offline without accounts or servers.';
  static String get inviteAddedSuccess => _isAr ? 'تمت إضافة الجهاز إلى المفضلة بنجاح' : 'Device added to favorites';
  static String get inviteInvalidInput => _isAr ? 'صيغة الرابط أو IP:Port غير صالحة' : 'Invalid invite link or IP:Port format';
  static String get copyInviteLink => _isAr ? 'نسخ رابط الدعوة' : 'Copy invite link';
  static String get inviteLinkCopied => _isAr ? 'تم نسخ رابط الدعوة' : 'Invite link copied';

  // In-chat translation
  static String get translateMessage => _isAr ? 'ترجمة' : 'Translate';
  static String get translatingLabel => _isAr ? 'جارٍ الترجمة...' : 'Translating...';
  static String get hideTranslation => _isAr ? 'إخفاء الترجمة' : 'Hide';
  static String get translationNotConfigured =>
      _isAr ? 'قم بضبط مزود الذكاء الاصطناعي في الإعدادات لتفعيل الترجمة' : 'Configure an AI provider in Settings to enable translation';
  static String translationFailed(Object e) => _isAr ? 'تعذرت الترجمة: $e' : 'Translation failed: $e';
  static String get translationModeLabel => _isAr ? 'وضع الترجمة' : 'Translation mode';
  static String get translationModeOnline => _isAr ? 'ترجمة قياسية (أونلاين، بدون ذكاء اصطناعي)' : 'Standard Translation (Online, No AI)';
  static String get translationModeOffline => _isAr ? 'ترجمة بدون إنترنت (على جهاز أندرويد)' : 'Offline Translation (Android On-Device)';
  static String get translationModeAi => _isAr ? 'ترجمة بالذكاء الاصطناعي' : 'AI Translation';
  static String get translationSkippedCode => _isAr ? 'تم تخطي الترجمة: النص يحتوي على كود أو أمر' : 'Skipped translation: text is code or a command';
  static String get translationAlreadyTargetLang => _isAr ? 'النص مكتوب بالفعل باللغة المحددة' : 'Text is already in the selected language';
  static String get translationNoInternet => _isAr ? 'لا يوجد اتصال بالإنترنت للترجمة' : 'No internet connection for translation';
  static String get translationTryOffline => _isAr ? 'بدون إنترنت' : 'Try Offline';
  static String get translationDownloadModel => _isAr ? 'تحميل نموذج الترجمة بدون إنترنت' : 'Download offline model';
  static String get translationModelDownloading => _isAr ? 'جارٍ تحميل نموذج اللغة...' : 'Downloading language model...';
  static String get translationModelReady => _isAr ? 'نموذج اللغة جاهز للاستخدام بدون إنترنت' : 'Offline language model is ready';
  static String get translationModelDownloadFailed => _isAr ? 'تعذر تحميل نموذج اللغة' : 'Failed to download language model';

  // VeSec AI Assistant
  static String get aiAssistantTitle => _isAr ? 'مساعد VeSec الذكي' : 'VeSec AI Assistant';
  static String get aiAssistantSub => _isAr ? 'BYOK: Gemini • OpenRouter • Groq • نماذج محلية' : 'BYOK: Gemini • OpenRouter • Groq • Local models';
  static String get aiProviderLabel => _isAr ? 'مزود الذكاء الاصطناعي' : 'AI provider';
  static String get aiApiKeyLabel => _isAr ? 'مفتاح API (محلي فقط ولا يُصدّر بالنسخ الاحتياطي)' : 'API key (local only, excluded from backups)';
  static String get aiModelLabel => _isAr ? 'معرّف النموذج (Model ID)' : 'Model ID';
  static String get aiBaseUrlLabel => _isAr ? 'عنوان الخادم المحلي (Base URL)' : 'Base URL';
  static String get aiTranslateLangLabel => _isAr ? 'لغة الترجمة الافتراضية' : 'Default translation language';
  static String get aiOpenAssistant => _isAr ? 'فتح المساعد الذكي' : 'Open AI Assistant';
  static String get aiTestConnection => _isAr ? 'اختبار الاتصال' : 'Test connection';
  static String aiConnectionOk(String model) => _isAr ? 'تم الاتصال بنجاح • $model' : 'Connected • $model';
  static String get aiErrInvalidKey => _isAr ? 'مفتاح API غير صالح أو مرفوض' : 'Invalid or unauthorized API key';
  static String get aiErrMissingKey => _isAr ? 'يرجى إدخال مفتاح API أولاً' : 'Please enter an API key first';
  static String get aiErrUnreachable => _isAr ? 'تعذر الوصول إلى الخادم — تحقق من الرابط أو الاتصال' : 'Endpoint unreachable — check URL or network';
  static String get aiErrTimeout => _isAr ? 'انتهت مهلة الاتصال بالخادم' : 'Connection timed out';
  static String get aiAskHint => _isAr ? 'اسأل عن VeSec أو اطلب تعديل إعداد...' : 'Ask about VeSec or request an action...';
  static String get aiConfirmAction => _isAr ? 'تأكيد تنفيذ الإجراء؟' : 'Confirm action?';
  static String get aiActionConfirmed => _isAr ? 'تم تنفيذ الإجراء' : 'Action executed';
  static String aiActionSentTo(String peer) => _isAr ? '✅ تم إرسال الرسالة إلى $peer' : '✅ Message sent to $peer';
  static String aiActionSettingUpdated(String key) => _isAr ? '✅ تم تحديث الإعداد: $key' : '✅ Setting updated: $key';
  static String get aiActionCancelled => _isAr ? 'تم إلغاء الإجراء' : 'Action cancelled';
  static String get aiActionSendCancelled => _isAr ? 'تم إلغاء الإرسال' : 'Sending cancelled';
  static String aiActionFailed(String err) => _isAr ? 'تعذر تنفيذ الإجراء: $err' : 'Action failed: $err';
  static String get aiEmptyReplyFallback =>
      _isAr ? 'لم يصل رد نصي من النموذج، حاول إعادة المحاولة.' : 'No text response was received from the model. Try again.';
  static String get aiLocalModelWarning => _isAr
      ? 'النماذج المحلية الضخمة (.gguf) قد تستهلك ذاكرة ومساحة عالية على أندرويد. يُنصح بربط Ollama عبر LAN أو مزود BYOK.'
      : 'Large on-device .gguf models consume significant RAM/storage on Android. Prefer LAN Ollama or a cloud BYOK provider.';
  static String get aiTab => _isAr ? 'المساعد' : 'AI';
  static String get aiNewChat => _isAr ? 'محادثة جديدة' : 'New chat';
  static String get aiChatHistory => _isAr ? 'سجل المحادثات' : 'Conversations';
  static String get aiNoSavedChats => _isAr ? 'لا توجد محادثات محفوظة بعد' : 'No saved conversations yet';
  static String get aiDeleteChat => _isAr ? 'حذف المحادثة' : 'Delete chat';
  static String get aiClearAllChats => _isAr ? 'مسح الكل' : 'Clear all';
  static String get aiWhereToStart => _isAr ? 'من أين نبدأ؟' : 'How can I help?';
  static String get aiSuggestExplain => _isAr ? 'اشرح إعدادات VeSec' : 'Explain VeSec settings';
  static String get aiSuggestTranslate => _isAr ? 'ترجم نص إلى الإنجليزية' : 'Translate text to English';
  static String get aiSuggestMessage => _isAr ? 'ابعت رسالة لجهاز على الشبكة' : 'Send a message to a peer';
  static String get aiSuggestCode => _isAr ? 'اكتب كود أو لخّص ملف' : 'Write code or summarize a file';
  static String get aiModeAppActions => _isAr ? 'تحكم بالتطبيق' : 'App Actions';
  static String get aiModeTranslate => _isAr ? 'ترجمة سريعة' : 'Quick Translate';
  static String get aiModeDeep => _isAr ? 'شرح مفصّل' : 'Deep Explain';
  static String get aiAttachTitle => _isAr ? 'إرفاق أو وضع مساعد' : 'Attach or switch mode';
  static String get aiAttachFiles => _isAr ? 'الملفات' : 'Files';
  static String get aiAttachPhotos => _isAr ? 'الصور' : 'Photos';
  static String get aiAttachCamera => _isAr ? 'الكاميرا' : 'Camera';
  static String get aiCopy => _isAr ? 'نسخ' : 'Copy';
  static String get aiCopied => _isAr ? 'تم النسخ' : 'Copied';
  static String get aiRegenerate => _isAr ? 'إعادة التوليد' : 'Regenerate';
  static String get aiSetupRequiredTitle => _isAr ? 'يلزم إعداد مفتاح API أو خادم محلي' : 'API key or local endpoint required';
  static String get aiSetupRequiredDesc => _isAr
      ? 'أضف مفتاح Gemini أو OpenRouter أو Groq أو رابط Ollama المحلي لبدء المحادثة.'
      : 'Add a Gemini, OpenRouter, or Groq API key or a local Ollama URL to start chatting.';
  static String get aiOpenSettings => _isAr ? 'إعدادات الذكاء الاصطناعي' : 'AI Settings';
  static String get aiComposerHint => _isAr ? 'اسأل المساعد...' : 'Ask anything...';
  static String get aiStop => _isAr ? 'إيقاف' : 'Stop';
  static String get aiStoppedResponse => _isAr ? 'تم إيقاف الرد.' : 'Response stopped.';
  static String get aiAttachedLabel => _isAr ? 'مرفق:' : 'Attached:';
  static String get aiQuickModeLabel => _isAr ? 'أوضاع سريعة' : 'Quick modes';
  static String get aiFetchModels => _isAr ? 'جلب النماذج' : 'Fetch Models';
  static String get aiSelectModel => _isAr ? 'اختر نموذجاً' : 'Select a model';
  static String get aiSearchModelsHint => _isAr ? 'ابحث في النماذج...' : 'Search models...';
  static String get aiNoModelsFound => _isAr ? 'لم يتم العثور على نماذج' : 'No models found';
  static String get aiCopyCode => _isAr ? 'نسخ الكود' : 'Copy code';
  static String get aiCodeCopied => _isAr ? 'تم نسخ الكود' : 'Code copied';
  static String get aiErrModelNotFound => _isAr
      ? 'النموذج غير موجود (404) — تحقق من معرّف النموذج أو اضغط "جلب النماذج"'
      : 'Model not found (404) — check the Model ID or tap "Fetch Models"';
  static String get aiErrTimeout90 =>
      _isAr ? 'انتهت مهلة الاتصال (90 ثانية) — حاول مرة أخرى أو جرّب نموذجاً أسرع' : 'Request timed out (90s) — try again or use a faster model';
  static String get aiUsageTitle => _isAr ? 'سقف الاستخدام' : 'Usage limits';
  static String get aiUsageDaily => _isAr ? 'الاستخدام الحالي (يومي)' : 'Current usage (daily)';
  static String get aiUsageWeekly => _isAr ? 'السقف الأسبوعي' : 'Weekly limit';
  static String aiUsagePercent(int pct) => _isAr ? 'تم استخدام $pct%' : '$pct% used';
  static String aiUsageResetsAt(String time) => _isAr ? 'يُعاد ضبط السقف عند $time' : 'Resets at $time';
  static String get aiUsageLocalUnlimited => _isAr ? 'محلي — بدون سقف استخدام' : 'Local — unlimited usage';
  static String get aiUsageReset => _isAr ? 'إعادة ضبط' : 'Reset';
  static String get aiUsageConfigure => _isAr ? 'تعديل السقف' : 'Edit limits';
  static String get aiDailyLimitLabel => _isAr ? 'الحد اليومي (Tokens)' : 'Daily token limit';
  static String get aiWeeklyLimitLabel => _isAr ? 'الحد الأسبوعي (Tokens)' : 'Weekly token limit';
  static String aiConnectingTo(String model) => _isAr ? 'جارٍ الاتصال بـ $model...' : 'Connecting to $model...';
  static String get aiThinking => _isAr ? 'جارٍ التفكير...' : 'Thinking...';
  static String get aiSearchHistoryHint => _isAr ? 'ابحث في المحادثات...' : 'Search conversations...';
  static String get aiEditMessage => _isAr ? 'تعديل الرسالة' : 'Edit message';
  static String get aiEditAndResend => _isAr ? 'تعديل وإعادة إرسال' : 'Save & resend';
  static String get aiExportChat => _isAr ? 'تصدير المحادثة' : 'Export chat';
  static String get aiExportMd => _isAr ? 'حفظ كـ Markdown (.md)' : 'Save as Markdown (.md)';
  static String get aiExportTxt => _isAr ? 'حفظ كـ نص (.txt)' : 'Save as Text (.txt)';
  static String get aiExportSendLan => _isAr ? 'إرسال عبر الشبكة (VeSec)' : 'Send over LAN (VeSec)';
  static String aiExportSaved(String path) => _isAr ? 'تم الحفظ في:\n$path' : 'Saved to:\n$path';

  // Resumable update downloader
  static String get updatePause => _isAr ? 'إيقاف مؤقت' : 'Pause';
  static String get updateResume => _isAr ? 'استكمال' : 'Resume';
  static String get updatePausedStatus => _isAr ? 'تم إيقاف التنزيل مؤقتاً — يمكنك الاستكمال لاحقاً' : 'Download paused — resume anytime';
  static String get updateReusingVerified => _isAr ? 'تم العثور على التحديث المحمّل مسبقاً — جارٍ التحقق...' : 'Found cached update — verifying...';
  static String get updateRestartingStage => _isAr ? 'جارٍ تثبيت التحديث وإعادة تشغيل VeSec...' : 'Installing update and restarting VeSec...';
  static String updateAppliedSuccess(String version) =>
      _isAr ? 'تم تحديث VeSec بنجاح إلى الإصدار v$version' : 'VeSec updated successfully to v$version';
  static String updateNotAppliedWarning(String logPath) =>
      _isAr ? 'لم يتم تطبيق التحديث — راجع السجل: $logPath' : 'Update did not apply — check log: $logPath';

  // Phase 1: Floating Capture, Image Editor & Video Range Trimmer
  static String get floatingCapture => _isAr ? 'أيقونة عائمة' : 'Floating Capture';
  static String get mediaCaptureSheetTitle => _isAr ? 'التقاط وتحرير الوسائط' : 'Media Capture & Editor';
  static String get windowsCaptureFullScreen => _isAr ? 'التقاط لقطة شاشة (كامل الشاشة)' : 'Take Screenshot (Full Screen)';
  static String get windowsCaptureRegion => _isAr ? 'التقاط منطقة من الشاشة (Ctrl+Shift+S)' : 'Capture Screen Region (Ctrl+Shift+S)';
  static String get windowsEditClipboardImage => _isAr ? 'تحرير الصورة في الحافظة' : 'Edit Image from Clipboard';
  static String get windowsClipboardEmpty => _isAr
      ? 'لا توجد صورة في الحافظة حالياً (التقط صورة أولاً بـ Win+Shift+S).'
      : 'No image found in clipboard (capture one first with Win+Shift+S).';
  static String get pickImageToEdit => _isAr ? 'اختيار صورة للتحرير' : 'Pick image to edit';
  static String get captureImageToEdit => _isAr ? 'التقاط صورة وتحريرها' : 'Capture photo to edit';
  static String get trimVideoOption => _isAr ? 'قص مقطع فيديو (تحديد النطاق)' : 'Trim video range';
  static String get overlayFallbackNote => _isAr
      ? 'ملاحظة: الأيقونة العائمة على مستوى النظام قيد التطوير للمرحلة الثانية. يمكنك استخدام هذه القائمة السريعة أو اختصار لقطة الشاشة حالياً.'
      : 'Note: System-wide floating overlay capture is planned for Phase 2. Use this quick sheet or screenshot shortcut for now.';
  static String get imageEditorTitle => _isAr ? 'محرر الصور السريع' : 'Quick Image Editor';
  static String get editorToolDraw => _isAr ? 'رسم' : 'Draw';
  static String get editorToolHighlight => _isAr ? 'تظليل' : 'Highlight';
  static String get editorToolRedact => _isAr ? 'إخفاء / طمس' : 'Redact';
  static String get editorToolArrow => _isAr ? 'سهم' : 'Arrow';
  static String get editorToolRect => _isAr ? 'مستطيل' : 'Rect';
  static String get editorToolCircle => _isAr ? 'دائرة' : 'Circle';
  static String get editorToolText => _isAr ? 'نص' : 'Text';
  static String get editorAddTextHint => _isAr ? 'اكتب النص...' : 'Enter text...';
  static String get editorStrokeWidthLabel => _isAr ? 'السُمك' : 'Width';
  static String get editorBlurIntensityLabel => _isAr ? 'قوة الطمس' : 'Blur';
  static String get editorAspectOriginal => _isAr ? 'أصلي' : 'Original';
  static String get editorExportFormatLabel => _isAr ? 'الصيغة' : 'Format';
  static String get editorSaveAndQueue => _isAr ? 'حفظ وإضافة للإرسال' : 'Save & Queue';
  static String get editorCopyClipboard => _isAr ? 'نسخ للحافظة' : 'Copy';
  static String get editorCopiedClipboard => _isAr ? 'تم نسخ الصورة إلى الحافظة' : 'Image copied to clipboard';
  static String get editorCopyFailed => _isAr ? 'تعذر نسخ الصورة إلى الحافظة على هذا الجهاز' : 'Could not copy image to clipboard on this device';
  static String get editorUndo => _isAr ? 'تراجع' : 'Undo';
  static String get editorRedo => _isAr ? 'إعادة' : 'Redo';
  static String get editorClear => _isAr ? 'مسح الكل' : 'Reset All';
  static String get editorQueuedSuccess => _isAr ? 'تم حفظ الصورة وإضافتها لقائمة الإرسال' : 'Edited image saved and added to send queue';
  static String get editorSaveFailed => _isAr ? 'تعذر حفظ الصورة المعدّلة' : 'Could not save edited image';
  static String get videoTrimmerTitle => _isAr ? 'قص نطاق الفيديو' : 'Video Range Trimmer';
  static String get pickVideoButton => _isAr ? 'اختيار فيديو' : 'Pick Video';
  static String get videoNoFileSelected => _isAr ? 'لم يتم اختيار فيديو بعد' : 'No video selected yet';
  static String get videoNativeAvailable =>
      _isAr ? 'أداة ffmpeg متوفرة: سيتم قص الفيديو محلياً بدون إعادة ترميز.' : 'ffmpeg detected: local lossless stream-copy trimming is available.';
  static String get videoNativeUnavailable => _isAr
      ? 'أداة القص المحلية غير مدمجة على هذا الجهاز حالياً. يمكنك حفظ ملف نطاق القص (.trim.json) أو إرسال الفيديو الأصلي بأمان.'
      : 'Native video trimmer binary is not bundled on this device yet. You can safely queue a .trim.json range file or the original video.';
  static String get videoQueueWithMeta => _isAr ? 'حفظ النطاق وإرسال' : 'Queue Clip / Metadata';
  static String get videoQueueOriginal => _isAr ? 'إضافة الفيديو الأصلي' : 'Queue Original';
  static String get videoTrimRangeLabel => _isAr ? 'نطاق القص' : 'Trim range';
  static String get videoMaxDurationLabel => _isAr ? 'أقصى مدة' : 'Max duration';
  static String get videoQualityPresetLabel => _isAr ? 'الجودة / الحجم' : 'Quality / Size';
  static String get videoQualityOriginal => _isAr ? 'الأصلي' : 'Original';
  static String get videoQualityBalanced => _isAr ? 'متوسط' : 'Balanced';
  static String get videoQualitySmall => _isAr ? 'خفيف' : 'Small';
  static String get videoTrimmedSuccess => _isAr ? 'تم قص الفيديو وإضافته لقائمة الإرسال' : 'Trimmed video queued for sending';
  static String get videoMetaQueuedSuccess => _isAr ? 'تم حفظ بيانات نطاق القص وإضافتها للإرسال' : 'Trim metadata queued for sending';
  static String get videoTrimFallbackError =>
      _isAr ? 'تعذر القص التلقائي — تمت إضافة بيانات النطاق بأمان بدلاً من ذلك.' : 'Auto-trim failed — queued trim metadata safely instead.';

  // Phase 2: Native Android Floating Capture Bubble
  static String get startFloatingBubble => _isAr ? 'تشغيل الأيقونة العائمة (لقطة / تسجيل شاشة)' : 'Start Floating Bubble (Screenshot / Record)';
  static String get stopFloatingBubble => _isAr ? 'إيقاف الأيقونة العائمة' : 'Stop Floating Bubble';
  static String get overlayPermissionNeeded =>
      _isAr ? 'يرجى تفعيل إذن "العرض فوق التطبيقات الأخرى" ثم إعادة المحاولة.' : 'Please allow "Display over other apps" permission, then try again.';
  static String get floatingBubbleStarted => _isAr ? 'تم تشغيل أيقونة VeSec العائمة' : 'VeSec floating bubble started';
  static String get floatingBubbleStopped => _isAr ? 'تم إيقاف أيقونة VeSec العائمة' : 'VeSec floating bubble stopped';

  // On-demand chat media preview & streaming
  static String get chatMediaAutoDownloadLabel => _isAr ? 'تنزيل وسائط الدردشة تلقائياً' : 'Chat Media Auto-Download';
  static String get chatMediaAutoDownloadSub => _isAr
      ? 'إيقاف (افتراضي): معاينة وبث مباشر بدون حفظ تلقائي. تشغيل: حفظ في التنزيلات.'
      : 'Off (default): Preview & stream only. On: Auto-save to Downloads.';
  static String get chatMediaUnavailable => _isAr ? 'الجهاز المرسل غير متصل / الوسائط غير متاحة' : 'Sender offline / Media unavailable';
  static String get chatStreamVideo => _isAr ? 'بث مباشر' : 'Stream';
  static String get chatDownloadMedia => _isAr ? 'تنزيل' : 'Download';
  static String get chatDownloadingMedia => _isAr ? 'جارٍ التنزيل...' : 'Downloading...';
  static String chatMediaSaved(String path) => _isAr ? 'تم حفظ الملف: $path' : 'Saved to: $path';
  static String get chatMediaDownloadFailed => _isAr ? 'فشل التنزيل — تأكد من اتصال المرسل' : 'Download failed — sender may be offline';
  static String get chatOpenLinkFailed => _isAr ? 'تعذر فتح الرابط' : 'Could not open link';

  // Windows PowerShell (Admin) updater button
  static String get updateViaPowerShellAdmin => _isAr ? 'تحديث عبر PowerShell (كمسؤول)' : 'Update via PowerShell (Admin)';
  static String get updateViaPowerShellAdminSub =>
      _isAr ? 'يفتح نافذة PowerShell بصلاحيات المسؤول لتحديث VeSec مباشرة' : 'Opens an elevated PowerShell window ready to run the updater';
  static String get updateViaPowerShellCopied =>
      _isAr ? 'تم فتح PowerShell (كمسؤول) ونسخ الأمر للحافظة كنسخة احتياطية' : 'Opened PowerShell (Admin) and copied command to clipboard as backup';
  static String get updateViaPowerShellFailed =>
      _isAr ? 'تعذر فتح PowerShell — تم نسخ الأمر للحافظة لتشغيله يدوياً' : 'Could not launch PowerShell — command copied to clipboard';

  // Hybrid voice/media cache & permanent deletion controls
  static String get deleteSingleMediaTitle => _isAr ? 'حذف الملف نهائياً' : 'Delete Permanently';
  static String get deleteSingleMediaWarning =>
      _isAr ? 'سيتم حذف هذا الملف نهائياً ولا يمكن التراجع عن ذلك.' : 'This file will be permanently deleted and cannot be undone.';
  static String get deleteSinglePersonalFileNote => _isAr
      ? 'ملاحظة: سيتم حذف الرسالة والنسخة المخزنة مؤقتاً فقط، ولن يُحذف ملفك الأصلي من جهازك.'
      : 'Note: Only the chat message and any app-cached copy will be removed; your original file will not be deleted.';
  static String get clearAllChatMediaMenu => _isAr ? 'حذف جميع الملفات المرسلة والريكوردات' : 'Clear all sent files & voice notes';
  static String get clearAllChatMediaWarning => _isAr
      ? 'سيتم مسح ملفات الشات والريكوردات والكاش فقط، ولن يتم حذف ملفاتك الشخصية (مثل الفيديوهات أو الـ PDF) من جهازك. لا يمكن التراجع عن ذلك.'
      : 'Only chat files, voice notes, and app cache will be cleared. Your personal device files (such as videos or PDFs) will NOT be deleted. This cannot be undone.';
  static String clearAllChatMediaSize(String size) => _isAr ? 'المساحة التي سيتم تحريرها: $size' : 'Space to be freed: $size';
  static String clearAllChatMediaDone(int count, String size) => _isAr ? 'تم حذف $count عنصر وتحرير $size' : 'Deleted $count item(s) and freed $size';
  static String get dontAskMeAgain => _isAr ? 'لا تسألني مرة أخرى' : "Don't ask me again";
  static String get askBeforePermanentDelete => _isAr ? 'تأكيد قبل الحذف النهائي' : 'Ask before permanent delete';
  static String get askBeforePermanentDeleteSub => _isAr
      ? 'عرض رسالة تحذير قبل حذف ملفات الشات والريكوردات نهائياً'
      : 'Show a warning dialog before permanently deleting chat media or voice notes';
  static String get deletePermanently => _isAr ? 'حذف نهائي' : 'Delete';

  // Granular Media & File Open Behavior settings
  static String get mediaOpenBehaviorTitle => _isAr ? 'طريقة فتح الملفات والميديا' : 'Media & File Open Behavior';
  static String get mediaOpenBehaviorSub =>
      _isAr ? 'اختر الفتح داخل التطبيق أو في تطبيق خارجي لكل نوع ملف' : 'Choose In-App preview or External App for each file type';
  static String get allInApp => _isAr ? 'الكل داخل التطبيق' : 'All In-App';
  static String get allExternal => _isAr ? 'الكل خارجي' : 'All External';
  static String get openInAppLabel => _isAr ? 'داخل التطبيق' : 'In-App';
  static String get openExternalLabel => _isAr ? 'تطبيق خارجي' : 'External App';
  static String get openTypeAudio => _isAr ? 'الريكوردات والصوتيات' : 'Voice Notes / Audio';
  static String get openTypeImages => _isAr ? 'الصور' : 'Images';
  static String get openTypeVideos => _isAr ? 'الفيديوهات' : 'Videos';
  static String get openTypePdf => _isAr ? 'ملفات PDF' : 'PDF Documents';
  static String get openTypeCodeText => _isAr ? 'الأكواد والنصوص' : 'Code & Text Files';
  static String get openTypeZip => _isAr ? 'الأرشيفات (ZIP)' : 'ZIP Archives';
  static String get openTypeLinks => _isAr ? 'الروابط (URLs)' : 'Links / URLs';
}
