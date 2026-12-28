import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/color_mode.dart';
import 'package:localsend_app/model/persistence/favorite_device.dart';
import 'package:localsend_app/model/send_mode.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Exports app preferences and trusted/favorite devices to a JSON file.
Future<void> exportSettingsBackup(BuildContext context, Ref ref) async {
  try {
    final settings = ref.read(settingsProvider);
    final favorites = ref.read(favoritesProvider);

    final payload = <String, dynamic>{
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': {
        'alias': settings.alias,
        'theme': settings.theme.name,
        'colorMode': settings.colorMode.name,
        'customColor': settings.customColor.toARGB32(),
        'locale': settings.locale?.languageTag,
        'port': settings.port,
        'destination': settings.destination,
        'saveToGallery': settings.saveToGallery,
        'saveToHistory': settings.saveToHistory,
        'quickSave': settings.quickSave,
        'quickSaveFromFavorites': settings.quickSaveFromFavorites,
        'autoFinish': settings.autoFinish,
        'enableAnimations': settings.enableAnimations,
        'https': settings.https,
        'sendMode': settings.sendMode.name,
        'createChecksums': settings.createChecksums,
        'verifyChecksums': settings.verifyChecksums,
        'sortFilesByType': settings.sortFilesByType,
        'warnBeforeAutoAcceptApk': settings.warnBeforeAutoAcceptApk,
        'defaultStartTab': settings.defaultStartTab,
        'stripExifMetadata': settings.stripExifMetadata,
        'convertModernImagesToJpg': settings.convertModernImagesToJpg,
        'arabicFontFamily': settings.arabicFontFamily,
        'favoritesOnlyMode': settings.favoritesOnlyMode,
        'autoZipFolders': settings.autoZipFolders,
        'incomingRequestSound': settings.incomingRequestSound,
        'transferCompleteSound': settings.transferCompleteSound,
        'maxConcurrentTransfers': settings.maxConcurrentTransfers,
        'skipChecksumForLargeFiles': settings.skipChecksumForLargeFiles,
        'forceIpv4': settings.forceIpv4,
        'maxTransferSpeedMbps': settings.maxTransferSpeedMbps,
        'autoCopyTextFromFavorites': settings.autoCopyTextFromFavorites,
        'autoOpenUrlsFromFavorites': settings.autoOpenUrlsFromFavorites,
        'duplicateConflictStrategy': settings.duplicateConflictStrategy,
        'enableHaptics': settings.enableHaptics,
        'notificationPrivacyMode': settings.notificationPrivacyMode,
        'autoStopServerMinutes': settings.autoStopServerMinutes,
        'receiveOnceMode': settings.receiveOnceMode,
      },
      'favorites': favorites.map((f) => f.toJson()).toList(),
    };

    final jsonBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(payload));
    final savedPath = await FilePicker.saveFile(
      dialogTitle: ModStrings.backupAndRestore,
      fileName: 'localsend_mod_settings.json',
      type: FileType.custom,
      allowedExtensions: ['json'],
      bytes: jsonBytes,
    );

    if (context.mounted && savedPath != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ModStrings.settingsExported)),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ModStrings.exportFailed(e))),
      );
    }
  }
}

/// Imports app preferences and trusted/favorite devices from a JSON backup file.
Future<void> importSettingsBackup(BuildContext context, Ref ref) async {
  try {
    final result = await FilePicker.pickFiles(
      dialogTitle: ModStrings.backupAndRestore,
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final picked = result.files.first;
    final String content;
    if (picked.bytes != null) {
      content = utf8.decode(picked.bytes!);
    } else if (picked.path != null) {
      content = await File(picked.path!).readAsString();
    } else {
      return;
    }

    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup JSON format.');
    }

    final s = decoded['settings'];
    if (s is Map<String, dynamic>) {
      final notifier = ref.notifier(settingsProvider);
      if (s['alias'] is String) await notifier.setAlias(s['alias'] as String);
      if (s['theme'] is String) {
        final match = ThemeMode.values.where((t) => t.name == s['theme']);
        if (match.isNotEmpty) await notifier.setTheme(match.first);
      }
      if (s['colorMode'] is String) {
        final match = ColorMode.values.where((m) => m.name == s['colorMode']);
        if (match.isNotEmpty) await notifier.setColorMode(match.first);
      }
      if (s['customColor'] is int) await notifier.setCustomColor(Color(s['customColor'] as int));
      if (s['locale'] is String) {
        final match = AppLocale.values.where((l) => l.languageTag == s['locale']);
        if (match.isNotEmpty) {
          await notifier.setLocale(match.first);
          await LocaleSettings.setLocale(match.first);
        }
      }
      if (s['port'] is int) await notifier.setPort(s['port'] as int);
      if (s['destination'] is String?) await notifier.setDestination(s['destination'] as String?);
      if (s['saveToGallery'] is bool) await notifier.setSaveToGallery(s['saveToGallery'] as bool);
      if (s['saveToHistory'] is bool) await notifier.setSaveToHistory(s['saveToHistory'] as bool);
      if (s['quickSave'] is bool) await notifier.setQuickSave(s['quickSave'] as bool);
      if (s['quickSaveFromFavorites'] is bool) {
        await notifier.setQuickSaveFromFavorites(s['quickSaveFromFavorites'] as bool);
      }
      if (s['autoFinish'] is bool) await notifier.setAutoFinish(s['autoFinish'] as bool);
      if (s['enableAnimations'] is bool) await notifier.setEnableAnimations(s['enableAnimations'] as bool);
      if (s['https'] is bool) await notifier.setHttps(s['https'] as bool);
      if (s['sendMode'] is String) {
        final match = SendMode.values.where((m) => m.name == s['sendMode']);
        if (match.isNotEmpty) await notifier.setSendMode(match.first);
      }
      if (s['createChecksums'] is bool) await notifier.setCreateChecksums(s['createChecksums'] as bool);
      if (s['verifyChecksums'] is bool) await notifier.setVerifyChecksums(s['verifyChecksums'] as bool);
      if (s['sortFilesByType'] is bool) await notifier.setSortFilesByType(s['sortFilesByType'] as bool);
      if (s['warnBeforeAutoAcceptApk'] is bool) {
        await notifier.setWarnBeforeAutoAcceptApk(s['warnBeforeAutoAcceptApk'] as bool);
      }
      if (s['defaultStartTab'] is String) {
        await notifier.setDefaultStartTab(s['defaultStartTab'] as String);
      }
      if (s['stripExifMetadata'] is bool) {
        await notifier.setStripExifMetadata(s['stripExifMetadata'] as bool);
      }
      if (s['convertModernImagesToJpg'] is bool) {
        await notifier.setConvertModernImagesToJpg(s['convertModernImagesToJpg'] as bool);
      }
      if (s['arabicFontFamily'] is String && ModStrings.arabicFontFamilies.contains(s['arabicFontFamily'])) {
        await notifier.setArabicFontFamily(s['arabicFontFamily'] as String);
      }
      if (s['favoritesOnlyMode'] is bool) {
        await notifier.setFavoritesOnlyMode(s['favoritesOnlyMode'] as bool);
      }
      if (s['autoZipFolders'] is bool) {
        await notifier.setAutoZipFolders(s['autoZipFolders'] as bool);
      }
      if (s['incomingRequestSound'] is bool) {
        await notifier.setIncomingRequestSound(s['incomingRequestSound'] as bool);
      }
      if (s['transferCompleteSound'] is bool) {
        await notifier.setTransferCompleteSound(s['transferCompleteSound'] as bool);
      }
      if (s['maxConcurrentTransfers'] is int) {
        await notifier.setMaxConcurrentTransfers(s['maxConcurrentTransfers'] as int);
      }
      if (s['skipChecksumForLargeFiles'] is bool) {
        await notifier.setSkipChecksumForLargeFiles(s['skipChecksumForLargeFiles'] as bool);
      }
      if (s['forceIpv4'] is bool) {
        await notifier.setForceIpv4(s['forceIpv4'] as bool);
      }
      if (s['maxTransferSpeedMbps'] is int) {
        await notifier.setMaxTransferSpeedMbps(s['maxTransferSpeedMbps'] as int);
      }
      if (s['autoCopyTextFromFavorites'] is bool) {
        await notifier.setAutoCopyTextFromFavorites(s['autoCopyTextFromFavorites'] as bool);
      }
      if (s['autoOpenUrlsFromFavorites'] is bool) {
        await notifier.setAutoOpenUrlsFromFavorites(s['autoOpenUrlsFromFavorites'] as bool);
      }
      if (s['duplicateConflictStrategy'] is String) {
        await notifier.setDuplicateConflictStrategy(s['duplicateConflictStrategy'] as String);
      }
      if (s['enableHaptics'] is bool) {
        await notifier.setEnableHaptics(s['enableHaptics'] as bool);
      }
      if (s['notificationPrivacyMode'] is bool) {
        await notifier.setNotificationPrivacyMode(s['notificationPrivacyMode'] as bool);
      }
      if (s['autoStopServerMinutes'] is int) {
        await notifier.setAutoStopServerMinutes(s['autoStopServerMinutes'] as int);
      }
      if (s['receiveOnceMode'] is bool) {
        await notifier.setReceiveOnceMode(s['receiveOnceMode'] as bool);
      }
    }

    final favList = decoded['favorites'];
    if (favList is List) {
      final existing = ref.read(favoritesProvider);
      for (final item in favList) {
        if (item is Map<String, dynamic>) {
          final device = FavoriteDevice.fromJson(item);
          if (!existing.any((e) => e.fingerprint == device.fingerprint)) {
            await ref.redux(favoritesProvider).dispatchAsync(AddFavoriteAction(device));
          }
        }
      }
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ModStrings.settingsImported)),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ModStrings.importFailed(e))),
      );
    }
  }
}
