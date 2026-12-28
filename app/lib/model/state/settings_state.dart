import 'package:dart_mappable/dart_mappable.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/color_mode.dart';
import 'package:localsend_app/model/send_mode.dart';
import 'package:localsend_isolates/model/device.dart';

part 'settings_state.mapper.dart';

@MappableClass()
class SettingsState with SettingsStateMappable {
  final String showToken; // the token to show / maximize the window because only one instance is allowed
  final String alias;
  final ThemeMode theme;
  final ColorMode colorMode;
  final Color customColor; // seed color for ColorMode.custom
  final AppLocale? locale;
  final int port;
  final List<String>? networkWhitelist; // null = disabled
  final List<String>? networkBlacklist; // null = disabled
  final String multicastGroup;
  final String? destination; // null = default
  final bool saveToGallery; // only Android, iOS
  final bool saveToHistory;
  final bool quickSave; // automatically accept file requests
  final bool quickSaveFromFavorites; // automatically accept file requests from favorites
  final String? receivePin; // null = disabled
  final bool autoFinish; // automatically finish sessions
  final bool minimizeToTray; // minimize to tray instead of exiting the app
  final bool https;
  final SendMode sendMode;
  final bool saveWindowPlacement;
  final bool alwaysOnTop;
  final bool enableAnimations;
  final DeviceType? deviceType;
  final String? deviceModel;
  final bool shareViaLinkAutoAccept;
  final bool receiveViaLinkAutoAccept;
  final bool createChecksums; // create checksums when sending files
  final bool verifyChecksums; // verify checksums when receiving files
  final bool sortFilesByType; // sort received files into subfolders by extension
  final bool warnBeforeAutoAcceptApk; // disable quick-save for executable/APK files
  final String defaultStartTab; // 'receive', 'send', or 'history'
  final bool stripExifMetadata; // strip EXIF metadata from images before sending
  final bool convertModernImagesToJpg; // convert HEIC/WebP images to JPG before sending
  final String arabicFontFamily; // offline Arabic font family when locale is ar
  final bool favoritesOnlyMode; // show only favorite devices in nearby devices
  final bool autoZipFolders; // compress folders into a temporary .zip before sending
  final bool incomingRequestSound; // play default sound on incoming request
  final bool transferCompleteSound; // play default sound on transfer completion
  final int maxConcurrentTransfers; // 0 = default/auto, 1..3 = queue limit
  final bool skipChecksumForLargeFiles; // skip SHA-256 hashing for files > 1 GB
  final bool forceIpv4; // bind/use IPv4 addresses only
  final int maxTransferSpeedMbps; // 0 = unlimited, or 20, 10, 5, 2 MB/s
  final bool autoCopyTextFromFavorites;
  final bool autoOpenUrlsFromFavorites;
  final String duplicateConflictStrategy; // 'autoRename', 'overwrite', 'skip', 'ask'
  final bool enableHaptics;
  final bool notificationPrivacyMode;
  final int autoStopServerMinutes; // 0 = off, 10, 30
  final bool receiveOnceMode;
  final int discoveryTimeout;
  final bool advancedSettings;

  const SettingsState({
    required this.showToken,
    required this.alias,
    required this.theme,
    required this.colorMode,
    required this.customColor,
    required this.locale,
    required this.port,
    required this.networkWhitelist,
    required this.networkBlacklist,
    required this.multicastGroup,
    required this.destination,
    required this.saveToGallery,
    required this.saveToHistory,
    required this.quickSave,
    required this.quickSaveFromFavorites,
    required this.receivePin,
    required this.autoFinish,
    required this.minimizeToTray,
    required this.https,
    required this.sendMode,
    required this.saveWindowPlacement,
    required this.alwaysOnTop,
    required this.enableAnimations,
    required this.deviceType,
    required this.deviceModel,
    required this.shareViaLinkAutoAccept,
    required this.receiveViaLinkAutoAccept,
    required this.createChecksums,
    required this.verifyChecksums,
    required this.sortFilesByType,
    required this.warnBeforeAutoAcceptApk,
    required this.defaultStartTab,
    required this.stripExifMetadata,
    required this.convertModernImagesToJpg,
    required this.arabicFontFamily,
    required this.favoritesOnlyMode,
    required this.autoZipFolders,
    required this.incomingRequestSound,
    required this.transferCompleteSound,
    required this.maxConcurrentTransfers,
    required this.skipChecksumForLargeFiles,
    required this.forceIpv4,
    required this.maxTransferSpeedMbps,
    required this.autoCopyTextFromFavorites,
    required this.autoOpenUrlsFromFavorites,
    required this.duplicateConflictStrategy,
    required this.enableHaptics,
    required this.notificationPrivacyMode,
    required this.autoStopServerMinutes,
    required this.receiveOnceMode,
    required this.discoveryTimeout,
    required this.advancedSettings,
  });
}
