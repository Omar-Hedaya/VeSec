import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/color_mode.dart';
import 'package:localsend_app/model/persistence/favorite_device.dart';
import 'package:localsend_app/model/persistence/quick_save_mode.dart';
import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/model/send_mode.dart';
import 'package:localsend_app/provider/window_dimensions_provider.dart';
import 'package:localsend_app/util/alias_generator.dart';
import 'package:localsend_app/util/native/autostart_helper.dart';
import 'package:localsend_app/util/native/context_menu_helper.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/util/security_helper.dart';
import 'package:localsend_app/util/shared_preferences/shared_preferences_file.dart';
import 'package:localsend_app/util/shared_preferences/shared_preferences_portable.dart';
import 'package:localsend_app/util/ui/animations_status.dart';
import 'package:localsend_isolates/constants.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/stored_security_context.dart';
import 'package:logging/logging.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:uuid/uuid.dart';

part 'persistence_provider_migrations.dart';

final _logger = Logger('PersistenceService');

/// Incremented whenever chat style, background, gradient, density, or timestamp format changes.
final ValueNotifier<int> vesecChatAppearanceVersion = ValueNotifier<int>(0);

String get _windowsFile {
  final appData = Platform.environment['APPDATA'];
  return '$appData\\LocalSend\\settings.json';
}

String get _windowsLegacyFile {
  final appData = Platform.environment['APPDATA'];
  return '$appData\\org.localsend\\localsend_app\\shared_preferences.json';
}

// Version of the storage
const _version = 'ls_version';

// Security keys (generated on first app start)
const _securityContext = 'ls_security_context';

// WebRTC
const _signalingServers = 'ls_signaling_servers';
const _stunServers = 'ls_stun_servers';

// Received file history
const _receiveHistory = 'ls_receive_history';

// Favorites
const _favorites = 'ls_favorites';

// App Window Offset and Size info
const _windowOffsetX = 'ls_window_offset_x';
const _windowOffsetY = 'ls_window_offset_y';
const _windowWidth = 'ls_window_width';
const _windowHeight = 'ls_window_height';
const _saveWindowPlacement = 'ls_save_window_placement';
const _alwaysOnTop = 'ls_always_on_top';

// Settings
const _showToken = 'ls_show_token';
const _aliasKey = 'ls_alias';
const _themeKey = 'ls_theme'; // now called brightness
const _colorKey = 'ls_color';
const _customColorKey = 'ls_custom_color'; // RRGGBB hex, used by ColorMode.custom
const _localeKey = 'ls_locale';
const _portKey = 'ls_port';
const _networkWhitelistKey = 'ls_network_whitelist';
const _networkBlacklistKey = 'ls_network_blacklist';
const _timeoutKey = 'ls_timeout';
const _multicastGroupKey = 'ls_multicast_group';
const _destinationKey = 'ls_destination';
const _saveToGallery = 'ls_save_to_gallery';
const _saveToHistory = 'ls_save_to_history';
const _quickSave = 'ls_quick_save'; // a QuickSaveMode; was a bool until storage version 2 ('ls_quick_save_from_favorites' is merged into this key)
const _receivePin = 'ls_receive_pin';
const _autoFinish = 'ls_auto_finish';
const _minimizeToTray = 'ls_minimize_to_tray';
const _https = 'ls_https';
const _sendMode = 'ls_send_mode';
const _enableAnimations = 'ls_enable_animations';
const _deviceType = 'ls_device_type';
const _deviceModel = 'ls_device_model';
const _shareViaLinkAutoAccept = 'ls_share_via_link_auto_accept';
const _receiveViaLinkAutoAccept = 'ls_receive_via_link_auto_accept';
const _createChecksums = 'ls_create_checksums';
const _verifyChecksums = 'ls_verify_checksums';
const _sortFilesByType = 'ls_sort_files_by_type';
const _warnBeforeAutoAcceptApk = 'ls_warn_before_auto_accept_apk';
const _defaultStartTab = 'ls_default_start_tab';
const _stripExifMetadata = 'ls_strip_exif_metadata';
const _convertModernImagesToJpg = 'ls_convert_modern_images_to_jpg';
const _arabicFontFamily = 'ls_arabic_font_family';
const _favoritesOnlyMode = 'ls_favorites_only_mode';
const _autoZipFolders = 'ls_auto_zip_folders';
const _incomingRequestSound = 'ls_incoming_request_sound';
const _transferCompleteSound = 'ls_transfer_complete_sound';
const _maxConcurrentTransfers = 'ls_max_concurrent_transfers';
const _skipChecksumForLargeFiles = 'ls_skip_checksum_for_large_files';
const _forceIpv4 = 'ls_force_ipv4';
const _maxTransferSpeedMbps = 'ls_max_transfer_speed_mbps';
const _deferredSendQueue = 'ls_deferred_send_queue';
const _autoCopyTextFromFavorites = 'ls_auto_copy_text_favorites';
const _autoOpenUrlsFromFavorites = 'ls_auto_open_urls_favorites';
const _duplicateConflictStrategy = 'ls_duplicate_conflict_strategy';
const _enableHaptics = 'ls_enable_haptics';
const _notificationPrivacyMode = 'ls_notification_privacy_mode';
const _autoStopServerMinutes = 'ls_auto_stop_server_minutes';
const _receiveOnceMode = 'ls_receive_once_mode';
const _chatThreadsKey = 'ls_chat_threads_v1';
const _clipboardSyncDeviceKey = 'ls_clipboard_sync_device_v1';
const _pinnedQuickFilesKey = 'ls_pinned_quick_files_v1';
const _quietHoursEnabledKey = 'ls_quiet_hours_enabled_v1';
const _quietHoursStartKey = 'ls_quiet_hours_start_v1';
const _quietHoursEndKey = 'ls_quiet_hours_end_v1';
const _deviceMetaJsonKey = 'ls_device_meta_json_v1';
const _sharedFolderEnabledKey = 'ls_shared_folder_enabled_v1';
const _sharedFolderPathKey = 'ls_shared_folder_path_v1';
const _imageCompressionPresetKey = 'ls_image_compression_preset_v1';
const _blurIncomingThumbnailsKey = 'ls_blur_incoming_thumbnails_v1';
const _deviceGroupsJsonKey = 'ls_device_groups_json_v1';
const _autoBackupEnabledKey = 'ls_auto_backup_enabled_v1';
const _lastAutoBackupMsKey = 'ls_last_auto_backup_ms_v1';
const _recentAvgSpeedBpsKey = 'ls_recent_avg_speed_bps_v1';
const _recentEndpointsKey = 'ls_recent_endpoints_v1';
const _incognitoAliasModeKey = 'ls_incognito_alias_mode_v1';
const _windowsPostTransferActionKey = 'ls_win_post_transfer_action_v1';
const _preserveFileTimestampsKey = 'ls_preserve_file_timestamps_v1';
const _autoStartOnBootKey = 'ls_auto_start_on_boot_v1';
const _homeWifiSsidKey = 'ls_home_wifi_ssid_v1';
const _scheduledSendsJsonKey = 'ls_scheduled_sends_json_v1';
const _autoExtractIncomingZipKey = 'ls_auto_extract_incoming_zip_v1';
const _deleteZipAfterExtractKey = 'ls_delete_zip_after_extract_v1';
const _appLockEnabledKey = 'ls_app_lock_enabled_v1';
const _appLockPinKey = 'ls_app_lock_pin_v1';
const _defaultStartupTabKey = 'ls_default_startup_tab_v1';
const _lastUsedTabIndexKey = 'ls_last_used_tab_index_v1';
const _hotspotSsidKey = 'ls_hotspot_ssid_v1';
const _hotspotPasswordKey = 'ls_hotspot_password_v1';
const _watchFolderEnabledKey = 'ls_watch_folder_enabled_v1';
const _watchFolderPathKey = 'ls_watch_folder_path_v1';
const _watchFolderTargetIdKey = 'ls_watch_folder_target_id_v1';
const _deviceBandwidthJsonKey = 'ls_device_bandwidth_json_v1';
const _safeSsidGuardEnabledKey = 'ls_safe_ssid_guard_enabled_v1';
const _readOnlySafeModeKey = 'ls_read_only_safe_mode_v1';
const _blocklistPatternsKey = 'ls_blocklist_patterns_v1';
const _expiryTimersJsonKey = 'ls_expiry_timers_json_v1';
const _wolMacsJsonKey = 'ls_wol_macs_json_v1';
const _savedBookmarksJsonKey = 'ls_saved_bookmarks_json_v1';
const _showPerfStripKey = 'ls_show_perf_strip_v1';
const _muteVideoByDefaultKey = 'ls_mute_video_default_v1';
const _quietSmallFilesEnabledKey = 'ls_quiet_small_files_v1';
const _chatDraftsJsonKey = 'ls_chat_drafts_json_v1';
const _scratchpadDraftKey = 'ls_scratchpad_draft_v1';
const _autoPauseOnCallKey = 'ls_auto_pause_on_call_v1';
const _strictOriginalFilenameKey = 'ls_strict_original_filename_v1';
const _pinnedChatPeerIdsKey = 'ls_pinned_chat_peer_ids_v1';
const _wifiAllowlistSsidsKey = 'ls_wifi_allowlist_ssids_v1';
const _largeTransferLimitMbKey = 'ls_large_transfer_limit_mb_v1';
const _snoozeUntilMsKey = 'ls_snooze_until_ms_v1';
const _activeProfileKey = 'ls_active_profile_v1';
const _folderQuotaGbKey = 'ls_folder_quota_gb_v1';
const _autoSplitLargeFilesKey = 'ls_auto_split_large_files_v1';
const _amoledAntiBurnInKey = 'ls_amoled_anti_burn_in_v1';
const _sendPresetsJsonKey = 'ls_send_presets_json_v1';
const _antiSpamCooldownEnabledKey = 'ls_anti_spam_cooldown_v1';
const _respectGitignoreKey = 'ls_respect_gitignore_v1';
const _moveInsteadOfCopyKey = 'ls_move_instead_of_copy_v1';
const _skipEmptyFoldersKey = 'ls_skip_empty_folders_v1';
const _autoSleepAfterTransferKey = 'ls_auto_sleep_after_transfer_v1';
const _dismissedTipsKey = 'ls_dismissed_tips_v1';
const _chatBubbleStyleKey = 'ls_chat_bubble_style_v1';
const _chatGradientSentKey = 'ls_chat_gradient_sent_v1';
const _chatBackgroundStyleKey = 'ls_chat_bg_style_v1';
const _chatDensityKey = 'ls_chat_density_v1';
const _chatRoomsJsonKey = 'ls_chat_rooms_json_v1';
const _pinnedChatMessagesJsonKey = 'ls_pinned_chat_messages_json_v1';
const _globalUiScaleKey = 'ls_global_ui_scale_v1';
const _blurInRecentsKey = 'ls_blur_in_recents_v1';
const _selectedAppIconKey = 'ls_selected_app_icon_v1';
const _scheduledAmoledEnabledKey = 'ls_scheduled_amoled_v1';
const _ramOnlyTempModeKey = 'ls_ram_only_temp_mode_v1';
const _lowBatteryStopPercentKey = 'ls_low_battery_stop_pct_v1';
const _conflictSuffixStyleKey = 'ls_conflict_suffix_style_v1';
const _timestampFormatKey = 'ls_timestamp_format_v1';
const _secureWipeEnabledKey = 'ls_secure_wipe_enabled_v1';
const _thermalGuardEnabledKey = 'ls_thermal_guard_enabled_v1';
const _dailySentBytesKey = 'ls_daily_sent_bytes_v1';
const _dailyReceivedBytesKey = 'ls_daily_received_bytes_v1';
const _dailyCounterDateKey = 'ls_daily_counter_date_v1';
const _alertToneKey = 'ls_alert_tone_v1';
const _startMinimizedToTrayKey = 'ls_start_minimized_tray_v1';
const _autoHideStalePeersMinKey = 'ls_auto_hide_stale_min_v1';
const _historyNotesJsonKey = 'ls_history_notes_json_v1';
const _windowsPostReceiveHookKey = 'ls_win_post_recv_hook_v1';
const _hideFileExtensionsKey = 'ls_hide_file_extensions_v1';
const _ephemeralTransferModeKey = 'ls_ephemeral_transfer_mode_v1';
const _starredHistoryIdsKey = 'ls_starred_history_ids_v1';
const _advancedSettingsKey = 'ls_advanced_settings';
const _whatsNewKey = 'ls_whats_new';

final persistenceProvider = Provider<PersistenceService>((ref) {
  throw Exception('persistenceProvider not initialized');
});

/// This service abstracts the persistence layer.
class PersistenceService {
  final SharedPreferences _prefs;
  final bool isFirstAppStart;

  PersistenceService._(this._prefs, this.isFirstAppStart);

  static Future<PersistenceService> initialize({
    required bool supportsDynamicColors,
  }) async {
    SharedPreferences prefs;

    final portableStore = SharedPreferencesPortable();
    bool usingLegacyStore = false;
    if (checkPlatform(const [TargetPlatform.windows, TargetPlatform.linux, TargetPlatform.macOS]) && portableStore.exists()) {
      _logger.info('Using portable settings.');
      SharedPreferencesStorePlatform.instance = portableStore;
    } else if (defaultTargetPlatform == TargetPlatform.windows) {
      final legacyStore = SharedPreferencesFile(filePath: _windowsLegacyFile);
      if (legacyStore.exists()) {
        _logger.info('Using legacy settings. Will migrate in the next step.');
        SharedPreferencesStorePlatform.instance = legacyStore;
        usingLegacyStore = true;
      } else {
        SharedPreferencesStorePlatform.instance = SharedPreferencesFile(filePath: _windowsFile);
      }
    }

    final bool isFirstAppStart;
    final existingPrefs = await SharedPreferencesStorePlatform.instance.getAll();
    final existingVersion = existingPrefs['flutter.$_version'] as int?;
    _logger.info('Existing version: $existingVersion');
    isFirstAppStart = existingVersion == null && !usingLegacyStore && !existingPrefs.keys.any((key) => key.startsWith('flutter.ls_'));
    if (isFirstAppStart) {
      await SharedPreferencesStorePlatform.instance.setValue('Int', 'flutter.$_version', _latestVersion);
    } else {
      // Unversioned profiles in the current store may already contain string modes.
      // Only apply the repair migration; older migrations would replace those modes.
      final fromVersion = existingVersion ?? (usingLegacyStore ? 1 : 3);
      if (fromVersion < _latestVersion) {
        await _runMigrations(fromVersion);
      }
    }

    try {
      prefs = await SharedPreferences.getInstance();
    } catch (e) {
      if (checkPlatform([TargetPlatform.windows])) {
        _logger.info('Could not initialize SharedPreferences, trying to delete corrupted settings file', e);
        File(_windowsFile).deleteSync();
        prefs = await SharedPreferences.getInstance();
      } else {
        throw Exception('Could not initialize SharedPreferences');
      }
    }

    // Locale configuration upon persistence initialisation to prevent unlocalised Alias generation
    final persistedLocale = prefs.getString(_localeKey);
    if (persistedLocale == null) {
      await LocaleSettings.useDeviceLocale();
    } else {
      await LocaleSettings.setLocaleRaw(persistedLocale);
    }

    if (prefs.getString(_showToken) == null) {
      await prefs.setString(_showToken, const Uuid().v4());
    }

    if (prefs.getString(_aliasKey) == null) {
      await prefs.setString(_aliasKey, generateRandomAlias());
    }

    if (prefs.getString(_securityContext) == null) {
      await prefs.setString(_securityContext, jsonEncode(await generateSecurityContext()));
    }

    if (isFirstAppStart) {
      final systemAnimations = await getSystemAnimationsStatus();
      if (!systemAnimations) {
        _logger.info('System animations are disabled, disabling animations in the app.');
        await prefs.setBool(_enableAnimations, false);
      }
    }

    if (prefs.getString(_colorKey) == null) {
      await _initColorSetting(prefs, supportsDynamicColors);
    } else {
      // fix when device does not support dynamic colors
      final supported = supportsDynamicColors ? ColorMode.values : ColorMode.values.where((e) => e != ColorMode.system);
      final colorMode = supported.firstWhereOrNull((color) => color.name == prefs.getString(_colorKey));
      if (colorMode == null) {
        await _initColorSetting(prefs, supportsDynamicColors);
      }
    }

    // migrate legacy auto start settings (current implementation is stateless and relies on the Windows registry / file system)
    const launchAtStartupLegacyKey = 'ls_launch_at_startup';
    const launchMinimizedLegacyKey = 'ls_auto_start_launch_minimized';
    if (prefs.getBool(launchAtStartupLegacyKey) == true) {
      _logger.info('Enable auto start on legacy settings');
      await prefs.remove(launchAtStartupLegacyKey);
      await enableAutoStart(startHidden: prefs.getBool(launchMinimizedLegacyKey) == true);
      await prefs.remove(launchMinimizedLegacyKey);
    }

    return PersistenceService._(prefs, isFirstAppStart);
  }

  static Future<void> _initColorSetting(SharedPreferences prefs, bool supportsDynamicColors) async {
    await prefs.setString(
      _colorKey,
      ColorMode.oled.name,
    );
  }

  bool isPortableMode() {
    return SharedPreferencesStorePlatform.instance is SharedPreferencesPortable;
  }

  StoredSecurityContext getSecurityContext() {
    final contextRaw = _prefs.getString(_securityContext)!;
    return StoredSecurityContext.fromJson(jsonDecode(contextRaw));
  }

  Future<void> setSecurityContext(StoredSecurityContext context) async {
    await _prefs.setString(_securityContext, jsonEncode(context));
  }

  List<String>? getSignalingServers() {
    final serversRaw = _prefs.getString(_signalingServers);
    if (serversRaw == null) {
      return null;
    }

    return (jsonDecode(serversRaw) as List).cast<String>();
  }

  Future<void> setSignalingServers(List<String> servers) async {
    await _prefs.setString(_signalingServers, jsonEncode(servers));
  }

  List<String>? getStunServers() {
    final serversRaw = _prefs.getString(_stunServers);
    if (serversRaw == null) {
      return null;
    }

    return (jsonDecode(serversRaw) as List).cast<String>();
  }

  Future<void> setStunServers(List<String> servers) async {
    await _prefs.setString(_stunServers, jsonEncode(servers));
  }

  List<ReceiveHistoryEntry> getReceiveHistory() {
    final historyRaw = _prefs.getStringList(_receiveHistory) ?? [];
    return historyRaw.map((entry) => ReceiveHistoryEntry.fromJson(jsonDecode(entry))).toList();
  }

  Future<void> setReceiveHistory(List<ReceiveHistoryEntry> entries) async {
    final historyRaw = entries.map((entry) => jsonEncode(entry.toJson())).toList();
    await _prefs.setStringList(_receiveHistory, historyRaw);
  }

  List<FavoriteDevice> getFavorites() {
    final favoritesRaw = _prefs.getStringList(_favorites) ?? [];
    return favoritesRaw.map((entry) => FavoriteDevice.fromJson(jsonDecode(entry))).toList();
  }

  Future<void> setFavorites(List<FavoriteDevice> entries) async {
    final favoritesRaw = entries.map((entry) => jsonEncode(entry.toJson())).toList();
    await _prefs.setStringList(_favorites, favoritesRaw);
  }

  String getShowToken() {
    return _prefs.getString(_showToken)!;
  }

  String getAlias() {
    return _prefs.getString(_aliasKey) ?? generateRandomAlias();
  }

  Future<void> setAlias(String alias) async {
    await _prefs.setString(_aliasKey, alias);
  }

  ThemeMode getTheme() {
    final value = _prefs.getString(_themeKey);
    if (value == null) {
      return ThemeMode.dark;
    }
    return ThemeMode.values.firstWhereOrNull((theme) => theme.name == value) ?? ThemeMode.dark;
  }

  Future<void> setTheme(ThemeMode theme) async {
    await _prefs.setString(_themeKey, theme.name);
  }

  ColorMode getColorMode() {
    final value = _prefs.getString(_colorKey);
    if (value == null) {
      return ColorMode.oled;
    }
    return ColorMode.values.firstWhereOrNull((color) => color.name == value) ?? ColorMode.oled;
  }

  Future<void> setColorMode(ColorMode color) async {
    await _prefs.setString(_colorKey, color.name);
  }

  Color getCustomColor() {
    final value = _prefs.getString(_customColorKey);
    final rgb = value == null ? null : int.tryParse(value, radix: 16);
    if (rgb == null) {
      return Colors.teal;
    }
    return Color(0xff000000 | rgb);
  }

  Future<void> setCustomColor(Color color) async {
    await _prefs.setString(_customColorKey, color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2));
  }

  AppLocale? getLocale() {
    final value = _prefs.getString(_localeKey);
    if (value == null) {
      return null;
    }
    return AppLocale.values.firstWhereOrNull((locale) => locale.languageTag == value);
  }

  Future<void> setLocale(AppLocale? locale) async {
    if (locale == null) {
      await _prefs.remove(_localeKey);
    } else {
      await _prefs.setString(_localeKey, locale.languageTag);
    }
  }

  int getPort() {
    return _prefs.getInt(_portKey) ?? defaultPort;
  }

  Future<void> setPort(int port) async {
    await _prefs.setInt(_portKey, port);
  }

  List<String>? getNetworkWhitelist() {
    return _prefs.getStringList(_networkWhitelistKey);
  }

  Future<void> setNetworkWhitelist(List<String>? whitelist) async {
    if (whitelist == null) {
      await _prefs.remove(_networkWhitelistKey);
    } else {
      await _prefs.setStringList(_networkWhitelistKey, whitelist);
    }
  }

  List<String>? getNetworkBlacklist() {
    return _prefs.getStringList(_networkBlacklistKey);
  }

  Future<void> setNetworkBlacklist(List<String>? blacklist) async {
    if (blacklist == null) {
      await _prefs.remove(_networkBlacklistKey);
    } else {
      await _prefs.setStringList(_networkBlacklistKey, blacklist);
    }
  }

  int getDiscoveryTimeout() {
    return _prefs.getInt(_timeoutKey) ?? defaultDiscoveryTimeout;
  }

  Future<void> setDiscoveryTimeout(int timeout) async {
    await _prefs.setInt(_timeoutKey, timeout);
  }

  bool getShareViaLinkAutoAccept() {
    return _prefs.getBool(_shareViaLinkAutoAccept) ?? false;
  }

  Future<void> setShareViaLinkAutoAccept(bool shareViaLinkAutoAccept) async {
    await _prefs.setBool(_shareViaLinkAutoAccept, shareViaLinkAutoAccept);
  }

  bool getReceiveViaLinkAutoAccept() {
    return _prefs.getBool(_receiveViaLinkAutoAccept) ?? false;
  }

  Future<void> setReceiveViaLinkAutoAccept(bool receiveViaLinkAutoAccept) async {
    await _prefs.setBool(_receiveViaLinkAutoAccept, receiveViaLinkAutoAccept);
  }

  bool getCreateChecksums() {
    return _prefs.getBool(_createChecksums) ?? false;
  }

  Future<void> setCreateChecksums(bool createChecksums) async {
    await _prefs.setBool(_createChecksums, createChecksums);
  }

  bool getVerifyChecksums() {
    return _prefs.getBool(_verifyChecksums) ?? true;
  }

  Future<void> setVerifyChecksums(bool verifyChecksums) async {
    await _prefs.setBool(_verifyChecksums, verifyChecksums);
  }

  bool isSortFilesByType() {
    return _prefs.getBool(_sortFilesByType) ?? false;
  }

  Future<void> setSortFilesByType(bool sortFilesByType) async {
    await _prefs.setBool(_sortFilesByType, sortFilesByType);
  }

  bool isWarnBeforeAutoAcceptApk() {
    return _prefs.getBool(_warnBeforeAutoAcceptApk) ?? true;
  }

  Future<void> setWarnBeforeAutoAcceptApk(bool warnBeforeAutoAcceptApk) async {
    await _prefs.setBool(_warnBeforeAutoAcceptApk, warnBeforeAutoAcceptApk);
  }

  String getDefaultStartTab() {
    return _prefs.getString(_defaultStartTab) ?? 'receive';
  }

  Future<void> setDefaultStartTab(String defaultStartTab) async {
    await _prefs.setString(_defaultStartTab, defaultStartTab);
  }

  bool isStripExifMetadata() {
    return _prefs.getBool(_stripExifMetadata) ?? false;
  }

  Future<void> setStripExifMetadata(bool stripExifMetadata) async {
    await _prefs.setBool(_stripExifMetadata, stripExifMetadata);
  }

  bool isConvertModernImagesToJpg() {
    return _prefs.getBool(_convertModernImagesToJpg) ?? false;
  }

  Future<void> setConvertModernImagesToJpg(bool convertModernImagesToJpg) async {
    await _prefs.setBool(_convertModernImagesToJpg, convertModernImagesToJpg);
  }

  String getArabicFontFamily() {
    return _prefs.getString(_arabicFontFamily) ?? 'Noto Sans Arabic';
  }

  Future<void> setArabicFontFamily(String arabicFontFamily) async {
    await _prefs.setString(_arabicFontFamily, arabicFontFamily);
  }

  bool isFavoritesOnlyMode() {
    return _prefs.getBool(_favoritesOnlyMode) ?? false;
  }

  Future<void> setFavoritesOnlyMode(bool favoritesOnlyMode) async {
    await _prefs.setBool(_favoritesOnlyMode, favoritesOnlyMode);
  }

  bool isAutoZipFolders() {
    return _prefs.getBool(_autoZipFolders) ?? false;
  }

  Future<void> setAutoZipFolders(bool autoZipFolders) async {
    await _prefs.setBool(_autoZipFolders, autoZipFolders);
  }

  bool isIncomingRequestSound() {
    return _prefs.getBool(_incomingRequestSound) ?? true;
  }

  Future<void> setIncomingRequestSound(bool incomingRequestSound) async {
    await _prefs.setBool(_incomingRequestSound, incomingRequestSound);
  }

  bool isTransferCompleteSound() {
    return _prefs.getBool(_transferCompleteSound) ?? true;
  }

  Future<void> setTransferCompleteSound(bool transferCompleteSound) async {
    await _prefs.setBool(_transferCompleteSound, transferCompleteSound);
  }

  bool isChatMessageSound() {
    return _prefs.getBool('ls_chat_message_sound') ?? true;
  }

  Future<void> setChatMessageSound(bool enabled) async {
    await _prefs.setBool('ls_chat_message_sound', enabled);
  }

  /// Resets UI, chat style, background, density, gradient, timestamp, font scale,
  /// and notification sound preferences back to clean defaults WITHOUT touching
  /// transfer history, chat messages, favorites, or device pairing keys/identity.
  Future<void> resetUiPreferencesToDefaults() async {
    await _prefs.remove(_chatBubbleStyleKey);
    await _prefs.remove(_chatGradientSentKey);
    await _prefs.remove(_chatBackgroundStyleKey);
    await _prefs.remove(_chatDensityKey);
    await _prefs.remove(_timestampFormatKey);
    await _prefs.remove(_globalUiScaleKey);
    await _prefs.remove(_scheduledAmoledEnabledKey);
    await _prefs.remove(_alertToneKey);
    await _prefs.remove(_incomingRequestSound);
    await _prefs.remove(_transferCompleteSound);
    await _prefs.remove('ls_chat_message_sound');
    vesecChatAppearanceVersion.value++;
  }

  int getMaxConcurrentTransfers() {
    return _prefs.getInt(_maxConcurrentTransfers) ?? 0;
  }

  Future<void> setMaxConcurrentTransfers(int maxConcurrentTransfers) async {
    await _prefs.setInt(_maxConcurrentTransfers, maxConcurrentTransfers);
  }

  bool isSkipChecksumForLargeFiles() {
    return _prefs.getBool(_skipChecksumForLargeFiles) ?? false;
  }

  Future<void> setSkipChecksumForLargeFiles(bool skipChecksumForLargeFiles) async {
    await _prefs.setBool(_skipChecksumForLargeFiles, skipChecksumForLargeFiles);
  }

  bool isForceIpv4() {
    return _prefs.getBool(_forceIpv4) ?? false;
  }

  Future<void> setForceIpv4(bool forceIpv4) async {
    await _prefs.setBool(_forceIpv4, forceIpv4);
  }

  int getMaxTransferSpeedMbps() {
    return _prefs.getInt(_maxTransferSpeedMbps) ?? 0;
  }

  Future<void> setMaxTransferSpeedMbps(int maxTransferSpeedMbps) async {
    await _prefs.setInt(_maxTransferSpeedMbps, maxTransferSpeedMbps);
  }

  String? getDeferredSendQueueJson() {
    return _prefs.getString(_deferredSendQueue);
  }

  Future<void> setDeferredSendQueueJson(String json) async {
    await _prefs.setString(_deferredSendQueue, json);
  }

  bool isAutoCopyTextFromFavorites() {
    return _prefs.getBool(_autoCopyTextFromFavorites) ?? false;
  }

  Future<void> setAutoCopyTextFromFavorites(bool value) async {
    await _prefs.setBool(_autoCopyTextFromFavorites, value);
  }

  bool isAutoOpenUrlsFromFavorites() {
    return _prefs.getBool(_autoOpenUrlsFromFavorites) ?? false;
  }

  Future<void> setAutoOpenUrlsFromFavorites(bool value) async {
    await _prefs.setBool(_autoOpenUrlsFromFavorites, value);
  }

  String getDuplicateConflictStrategy() {
    return _prefs.getString(_duplicateConflictStrategy) ?? 'autoRename';
  }

  Future<void> setDuplicateConflictStrategy(String value) async {
    await _prefs.setString(_duplicateConflictStrategy, value);
  }

  bool isEnableHaptics() {
    return _prefs.getBool(_enableHaptics) ?? true;
  }

  Future<void> setEnableHaptics(bool value) async {
    await _prefs.setBool(_enableHaptics, value);
  }

  bool isNotificationPrivacyMode() {
    return _prefs.getBool(_notificationPrivacyMode) ?? false;
  }

  Future<void> setNotificationPrivacyMode(bool value) async {
    await _prefs.setBool(_notificationPrivacyMode, value);
  }

  int getAutoStopServerMinutes() {
    return _prefs.getInt(_autoStopServerMinutes) ?? 0;
  }

  Future<void> setAutoStopServerMinutes(int value) async {
    await _prefs.setInt(_autoStopServerMinutes, value);
  }

  bool isReceiveOnceMode() {
    return _prefs.getBool(_receiveOnceMode) ?? false;
  }

  Future<void> setReceiveOnceMode(bool value) async {
    await _prefs.setBool(_receiveOnceMode, value);
  }

  String? getChatThreadsJson() {
    return _prefs.getString(_chatThreadsKey);
  }

  Future<void> setChatThreadsJson(String value) async {
    await _prefs.setString(_chatThreadsKey, value);
  }

  String getMulticastGroup() {
    return _prefs.getString(_multicastGroupKey) ?? defaultMulticastGroup;
  }

  Future<void> setMulticastGroup(String group) async {
    await _prefs.setString(_multicastGroupKey, group);
  }

  String? getDestination() {
    return _prefs.getString(_destinationKey);
  }

  Future<void> setDestination(String? destination) async {
    if (destination == null) {
      await _prefs.remove(_destinationKey);
    } else {
      await _prefs.setString(_destinationKey, destination);
    }
  }

  bool isSaveToGallery() {
    return _prefs.getBool(_saveToGallery) ?? true;
  }

  Future<void> setSaveToGallery(bool saveToGallery) async {
    await _prefs.setBool(_saveToGallery, saveToGallery);
  }

  bool isSaveToHistory() {
    return _prefs.getBool(_saveToHistory) ?? true;
  }

  Future<void> setSaveToHistory(bool saveToHistory) async {
    await _prefs.setBool(_saveToHistory, saveToHistory);
  }

  bool getAdvancedSettingsEnabled() {
    return _prefs.getBool(_advancedSettingsKey) ?? false;
  }

  Future<void> setAdvancedSettingsEnabled(bool isEnabled) async {
    await _prefs.setBool(_advancedSettingsKey, isEnabled);
  }

  QuickSaveMode getQuickSave() {
    final value = _prefs.getString(_quickSave);
    return QuickSaveMode.values.firstWhereOrNull((mode) => mode.name == value) ?? QuickSaveMode.paired;
  }

  Future<void> setQuickSave(QuickSaveMode mode) async {
    await _prefs.setString(_quickSave, mode.name);
  }

  String? getReceivePin() {
    return _prefs.getString(_receivePin);
  }

  Future<void> setReceivePin(String? pin) async {
    if (pin == null) {
      await _prefs.remove(_receivePin);
    } else {
      await _prefs.setString(_receivePin, pin);
    }
  }

  bool isAutoFinish() {
    return _prefs.getBool(_autoFinish) ?? false;
  }

  Future<void> setAutoFinish(bool autoFinish) async {
    await _prefs.setBool(_autoFinish, autoFinish);
  }

  bool isMinimizeToTray() {
    return _prefs.getBool(_minimizeToTray) ?? false;
  }

  Future<void> setMinimizeToTray(bool minimizeToTray) async {
    await _prefs.setBool(_minimizeToTray, minimizeToTray);
  }

  bool isHttps() {
    return _prefs.getBool(_https) ?? true;
  }

  Future<void> setHttps(bool https) async {
    await _prefs.setBool(_https, https);
  }

  SendMode getSendMode() {
    return SendMode.values.firstWhereOrNull((m) => m.name == _prefs.getString(_sendMode)) ?? SendMode.single;
  }

  Future<void> setSendMode(SendMode mode) async {
    await _prefs.setString(_sendMode, mode.name);
  }

  Future<void> setWindowOffsetX(double x) async {
    await _prefs.setDouble(_windowOffsetX, x);
  }

  Future<void> setWindowOffsetY(double y) async {
    await _prefs.setDouble(_windowOffsetY, y);
  }

  Future<void> setWindowHeight(double height) async {
    await _prefs.setDouble(_windowHeight, height);
  }

  Future<void> setWindowWidth(double width) async {
    await _prefs.setDouble(_windowWidth, width);
  }

  WindowDimensions? getWindowLastDimensions() {
    Size? size;
    Offset? position;
    final offsetX = _prefs.getDouble(_windowOffsetX);
    final offsetY = _prefs.getDouble(_windowOffsetY);
    final width = _prefs.getDouble(_windowWidth);
    final height = _prefs.getDouble(_windowHeight);

    if (width != null && height != null) {
      size = Size(width, height);
    }

    if (offsetX != null && offsetY != null) {
      position = Offset(offsetX, offsetY);
    }

    if (size == null || position == null) {
      return null;
    }

    return WindowDimensions(
      position: position,
      size: size,
    );
  }

  Future<void> setSaveWindowPlacement(bool savePlacement) async {
    await _prefs.setBool(_saveWindowPlacement, savePlacement);
  }

  bool getSaveWindowPlacement() {
    if (!checkPlatformIsNotWaylandDesktop()) return false;
    return _prefs.getBool(_saveWindowPlacement) ?? true;
  }

  Future<void> setAlwaysOnTop(bool alwaysOnTop) async {
    await _prefs.setBool(_alwaysOnTop, alwaysOnTop);
  }

  bool getAlwaysOnTop() {
    return _prefs.getBool(_alwaysOnTop) ?? false;
  }

  Future<void> setEnableAnimations(bool enableAnimations) async {
    await _prefs.setBool(_enableAnimations, enableAnimations);
  }

  bool getEnableAnimations() {
    return _prefs.getBool(_enableAnimations) ?? true;
  }

  DeviceType? getDeviceType() {
    return DeviceType.values.firstWhereOrNull((m) => m.name == _prefs.getString(_deviceType));
  }

  Future<void> setDeviceType(DeviceType deviceType) async {
    await _prefs.setString(_deviceType, deviceType.name);
  }

  String? getDeviceModel() {
    return _prefs.getString(_deviceModel);
  }

  Future<void> setDeviceModel(String deviceModel) async {
    await _prefs.setString(_deviceModel, deviceModel);
  }

  String? getWhatsNew() {
    return _prefs.getString(_whatsNewKey);
  }

  Future<void> setWhatsNew(String version) async {
    await _prefs.setString(_whatsNewKey, version);
  }

  // Phase 5-7 Preferences
  String? getClipboardSyncDeviceId() => _prefs.getString(_clipboardSyncDeviceKey);

  Future<void> setClipboardSyncDeviceId(String? id) async {
    if (id == null || id.isEmpty) {
      await _prefs.remove(_clipboardSyncDeviceKey);
    } else {
      await _prefs.setString(_clipboardSyncDeviceKey, id);
    }
  }

  List<String> getPinnedQuickFiles() => _prefs.getStringList(_pinnedQuickFilesKey) ?? const [];

  Future<void> setPinnedQuickFiles(List<String> paths) async {
    await _prefs.setStringList(_pinnedQuickFilesKey, paths.take(4).toList());
  }

  bool isQuietHoursEnabled() => _prefs.getBool(_quietHoursEnabledKey) ?? false;

  Future<void> setQuietHoursEnabled(bool value) async => _prefs.setBool(_quietHoursEnabledKey, value);

  int getQuietHoursStart() => _prefs.getInt(_quietHoursStartKey) ?? 23;

  Future<void> setQuietHoursStart(int hour) async => _prefs.setInt(_quietHoursStartKey, hour.clamp(0, 23));

  int getQuietHoursEnd() => _prefs.getInt(_quietHoursEndKey) ?? 7;

  Future<void> setQuietHoursEnd(int hour) async => _prefs.setInt(_quietHoursEndKey, hour.clamp(0, 23));

  bool isCurrentlyInQuietHours() {
    if (!isQuietHoursEnabled()) return false;
    final nowHour = DateTime.now().hour;
    final start = getQuietHoursStart();
    final end = getQuietHoursEnd();
    if (start == end) return false;
    if (start < end) {
      return nowHour >= start && nowHour < end;
    }
    return nowHour >= start || nowHour < end;
  }

  String? getDeviceMetaJson() => _prefs.getString(_deviceMetaJsonKey);

  Future<void> setDeviceMetaJson(String value) async => _prefs.setString(_deviceMetaJsonKey, value);

  bool isSharedFolderEnabled() => _prefs.getBool(_sharedFolderEnabledKey) ?? false;

  Future<void> setSharedFolderEnabled(bool value) async => _prefs.setBool(_sharedFolderEnabledKey, value);

  String? getSharedFolderPath() => _prefs.getString(_sharedFolderPathKey);

  Future<void> setSharedFolderPath(String? path) async {
    if (path == null || path.isEmpty) {
      await _prefs.remove(_sharedFolderPathKey);
    } else {
      await _prefs.setString(_sharedFolderPathKey, path);
    }
  }

  String getImageCompressionPreset() => _prefs.getString(_imageCompressionPresetKey) ?? 'original';

  Future<void> setImageCompressionPreset(String preset) async => _prefs.setString(_imageCompressionPresetKey, preset);

  bool isBlurIncomingThumbnails() => _prefs.getBool(_blurIncomingThumbnailsKey) ?? false;

  Future<void> setBlurIncomingThumbnails(bool value) async => _prefs.setBool(_blurIncomingThumbnailsKey, value);

  String? getDeviceGroupsJson() => _prefs.getString(_deviceGroupsJsonKey);

  Future<void> setDeviceGroupsJson(String value) async => _prefs.setString(_deviceGroupsJsonKey, value);

  bool isAutoBackupEnabled() => _prefs.getBool(_autoBackupEnabledKey) ?? false;

  Future<void> setAutoBackupEnabled(bool value) async => _prefs.setBool(_autoBackupEnabledKey, value);

  int getLastAutoBackupMs() => _prefs.getInt(_lastAutoBackupMsKey) ?? 0;

  Future<void> setLastAutoBackupMs(int ms) async => _prefs.setInt(_lastAutoBackupMsKey, ms);

  int getRecentAvgSpeedBps() => _prefs.getInt(_recentAvgSpeedBpsKey) ?? (15 * 1024 * 1024);

  Future<void> setRecentAvgSpeedBps(int bps) async => _prefs.setInt(_recentAvgSpeedBpsKey, bps);

  // Phase 8-9 Preferences
  List<String> getRecentEndpoints() => _prefs.getStringList(_recentEndpointsKey) ?? const [];

  Future<void> addRecentEndpoint(String endpoint) async {
    final clean = endpoint.trim();
    if (clean.isEmpty) return;
    final list = [clean, ...getRecentEndpoints().where((e) => e != clean)].take(6).toList();
    await _prefs.setStringList(_recentEndpointsKey, list);
  }

  bool isIncognitoAliasMode() => _prefs.getBool(_incognitoAliasModeKey) ?? false;

  Future<void> setIncognitoAliasMode(bool value) async => _prefs.setBool(_incognitoAliasModeKey, value);

  String getWindowsPostTransferAction() => _prefs.getString(_windowsPostTransferActionKey) ?? 'none';

  Future<void> setWindowsPostTransferAction(String action) async => _prefs.setString(_windowsPostTransferActionKey, action);

  bool isPreserveFileTimestamps() => _prefs.getBool(_preserveFileTimestampsKey) ?? true;

  Future<void> setPreserveFileTimestamps(bool value) async => _prefs.setBool(_preserveFileTimestampsKey, value);

  bool isAutoStartOnBoot() => _prefs.getBool(_autoStartOnBootKey) ?? false;

  Future<void> setAutoStartOnBoot(bool value) async => _prefs.setBool(_autoStartOnBootKey, value);

  String? getHomeWifiSsid() => _prefs.getString(_homeWifiSsidKey);

  Future<void> setHomeWifiSsid(String? ssid) async {
    if (ssid == null || ssid.trim().isEmpty) {
      await _prefs.remove(_homeWifiSsidKey);
    } else {
      await _prefs.setString(_homeWifiSsidKey, ssid.trim());
    }
  }

  String? getScheduledSendsJson() => _prefs.getString(_scheduledSendsJsonKey);

  Future<void> setScheduledSendsJson(String value) async => _prefs.setString(_scheduledSendsJsonKey, value);

  bool isAutoExtractIncomingZip() => _prefs.getBool(_autoExtractIncomingZipKey) ?? false;

  Future<void> setAutoExtractIncomingZip(bool value) async => _prefs.setBool(_autoExtractIncomingZipKey, value);

  bool isDeleteZipAfterExtract() => _prefs.getBool(_deleteZipAfterExtractKey) ?? false;

  Future<void> setDeleteZipAfterExtract(bool value) async => _prefs.setBool(_deleteZipAfterExtractKey, value);

  bool isAppLockEnabled() => _prefs.getBool(_appLockEnabledKey) ?? false;

  Future<void> setAppLockEnabled(bool value) async => _prefs.setBool(_appLockEnabledKey, value);

  String? getAppLockPin() => _prefs.getString(_appLockPinKey);

  Future<void> setAppLockPin(String? pin) async {
    if (pin == null || pin.isEmpty) {
      await _prefs.remove(_appLockPinKey);
    } else {
      await _prefs.setString(_appLockPinKey, pin);
    }
  }

  String getDefaultStartupTab() => _prefs.getString(_defaultStartupTabKey) ?? 'receive';

  Future<void> setDefaultStartupTab(String tab) async => _prefs.setString(_defaultStartupTabKey, tab);

  int getLastUsedTabIndex() => _prefs.getInt(_lastUsedTabIndexKey) ?? 0;

  Future<void> setLastUsedTabIndex(int index) async => _prefs.setInt(_lastUsedTabIndexKey, index);

  // Phase 10 Preferences
  String getHotspotSsid() => _prefs.getString(_hotspotSsidKey) ?? '';

  Future<void> setHotspotSsid(String value) async => _prefs.setString(_hotspotSsidKey, value.trim());

  String getHotspotPassword() => _prefs.getString(_hotspotPasswordKey) ?? '';

  Future<void> setHotspotPassword(String value) async => _prefs.setString(_hotspotPasswordKey, value);

  bool isWatchFolderEnabled() => _prefs.getBool(_watchFolderEnabledKey) ?? false;

  Future<void> setWatchFolderEnabled(bool value) async => _prefs.setBool(_watchFolderEnabledKey, value);

  String? getWatchFolderPath() => _prefs.getString(_watchFolderPathKey);

  Future<void> setWatchFolderPath(String? path) async {
    if (path == null || path.isEmpty) {
      await _prefs.remove(_watchFolderPathKey);
    } else {
      await _prefs.setString(_watchFolderPathKey, path);
    }
  }

  String? getWatchFolderTargetId() => _prefs.getString(_watchFolderTargetIdKey);

  Future<void> setWatchFolderTargetId(String? id) async {
    if (id == null || id.isEmpty) {
      await _prefs.remove(_watchFolderTargetIdKey);
    } else {
      await _prefs.setString(_watchFolderTargetIdKey, id);
    }
  }

  String? getDeviceBandwidthJson() => _prefs.getString(_deviceBandwidthJsonKey);

  Future<void> setDeviceBandwidthJson(String value) async => _prefs.setString(_deviceBandwidthJsonKey, value);

  bool isSafeSsidGuardEnabled() => _prefs.getBool(_safeSsidGuardEnabledKey) ?? false;

  Future<void> setSafeSsidGuardEnabled(bool value) async => _prefs.setBool(_safeSsidGuardEnabledKey, value);

  bool isReadOnlySafeMode() => _prefs.getBool(_readOnlySafeModeKey) ?? false;

  Future<void> setReadOnlySafeMode(bool value) async => _prefs.setBool(_readOnlySafeModeKey, value);

  // Phase 11-13 Preferences
  List<String> getBlocklistPatterns() => _prefs.getStringList(_blocklistPatternsKey) ?? const ['.tmp', '.part', 'Thumbs.db', '.DS_Store'];

  Future<void> setBlocklistPatterns(List<String> patterns) async => _prefs.setStringList(_blocklistPatternsKey, patterns);

  String? getExpiryTimersJson() => _prefs.getString(_expiryTimersJsonKey);

  Future<void> setExpiryTimersJson(String value) async => _prefs.setString(_expiryTimersJsonKey, value);

  String? getWolMacsJson() => _prefs.getString(_wolMacsJsonKey);

  Future<void> setWolMacsJson(String value) async => _prefs.setString(_wolMacsJsonKey, value);

  String? getSavedBookmarksJson() => _prefs.getString(_savedBookmarksJsonKey);

  Future<void> setSavedBookmarksJson(String value) async => _prefs.setString(_savedBookmarksJsonKey, value);

  bool isShowPerfStrip() => _prefs.getBool(_showPerfStripKey) ?? false;

  Future<void> setShowPerfStrip(bool value) async => _prefs.setBool(_showPerfStripKey, value);

  bool isMuteVideoByDefault() => _prefs.getBool(_muteVideoByDefaultKey) ?? true;

  Future<void> setMuteVideoByDefault(bool value) async => _prefs.setBool(_muteVideoByDefaultKey, value);

  bool isQuietSmallFilesEnabled() => _prefs.getBool(_quietSmallFilesEnabledKey) ?? false;

  Future<void> setQuietSmallFilesEnabled(bool value) async => _prefs.setBool(_quietSmallFilesEnabledKey, value);

  String? getChatDraftsJson() => _prefs.getString(_chatDraftsJsonKey);

  Future<void> setChatDraftsJson(String value) async => _prefs.setString(_chatDraftsJsonKey, value);

  String getScratchpadDraft() => _prefs.getString(_scratchpadDraftKey) ?? '';

  Future<void> setScratchpadDraft(String value) async => _prefs.setString(_scratchpadDraftKey, value);

  bool isAutoPauseOnCall() => _prefs.getBool(_autoPauseOnCallKey) ?? false;

  Future<void> setAutoPauseOnCall(bool value) async => _prefs.setBool(_autoPauseOnCallKey, value);

  bool isStrictOriginalFilename() => _prefs.getBool(_strictOriginalFilenameKey) ?? true;

  Future<void> setStrictOriginalFilename(bool value) async => _prefs.setBool(_strictOriginalFilenameKey, value);

  List<String> getPinnedChatPeerIds() => _prefs.getStringList(_pinnedChatPeerIdsKey) ?? const [];

  Future<void> setPinnedChatPeerIds(List<String> ids) async => _prefs.setStringList(_pinnedChatPeerIdsKey, ids.take(3).toList());

  // Phase 14 Preferences
  List<String> getWifiAllowlistSsids() => _prefs.getStringList(_wifiAllowlistSsidsKey) ?? const [];

  Future<void> setWifiAllowlistSsids(List<String> ssids) async => _prefs.setStringList(_wifiAllowlistSsidsKey, ssids);

  int getLargeTransferLimitMb() => _prefs.getInt(_largeTransferLimitMbKey) ?? 500;

  Future<void> setLargeTransferLimitMb(int mb) async => _prefs.setInt(_largeTransferLimitMbKey, mb);

  int getSnoozeUntilMs() => _prefs.getInt(_snoozeUntilMsKey) ?? 0;

  Future<void> setSnoozeUntilMs(int ms) async => _prefs.setInt(_snoozeUntilMsKey, ms);

  bool isCurrentlySnoozed() => DateTime.now().millisecondsSinceEpoch < getSnoozeUntilMs();

  // Phase 15-17 Preferences
  String getActiveProfile() => _prefs.getString(_activeProfileKey) ?? 'home';

  Future<void> setActiveProfile(String profile) async => _prefs.setString(_activeProfileKey, profile);

  int getFolderQuotaGb() => _prefs.getInt(_folderQuotaGbKey) ?? 0;

  Future<void> setFolderQuotaGb(int gb) async => _prefs.setInt(_folderQuotaGbKey, gb);

  bool isAutoSplitLargeFiles() => _prefs.getBool(_autoSplitLargeFilesKey) ?? false;

  Future<void> setAutoSplitLargeFiles(bool value) async => _prefs.setBool(_autoSplitLargeFilesKey, value);

  bool isAmoledAntiBurnIn() => _prefs.getBool(_amoledAntiBurnInKey) ?? false;

  Future<void> setAmoledAntiBurnIn(bool value) async => _prefs.setBool(_amoledAntiBurnInKey, value);

  String? getSendPresetsJson() => _prefs.getString(_sendPresetsJsonKey);

  Future<void> setSendPresetsJson(String value) async => _prefs.setString(_sendPresetsJsonKey, value);

  bool isAntiSpamCooldownEnabled() => _prefs.getBool(_antiSpamCooldownEnabledKey) ?? true;

  Future<void> setAntiSpamCooldownEnabled(bool value) async => _prefs.setBool(_antiSpamCooldownEnabledKey, value);

  bool isRespectGitignore() => _prefs.getBool(_respectGitignoreKey) ?? true;

  Future<void> setRespectGitignore(bool value) async => _prefs.setBool(_respectGitignoreKey, value);

  // Phase 18 Preferences
  bool isMoveInsteadOfCopy() => _prefs.getBool(_moveInsteadOfCopyKey) ?? false;

  Future<void> setMoveInsteadOfCopy(bool value) async => _prefs.setBool(_moveInsteadOfCopyKey, value);

  bool isSkipEmptyFolders() => _prefs.getBool(_skipEmptyFoldersKey) ?? true;

  Future<void> setSkipEmptyFolders(bool value) async => _prefs.setBool(_skipEmptyFoldersKey, value);

  bool isAutoSleepAfterTransfer() => _prefs.getBool(_autoSleepAfterTransferKey) ?? false;

  Future<void> setAutoSleepAfterTransfer(bool value) async => _prefs.setBool(_autoSleepAfterTransferKey, value);

  bool isTipDismissed(String tipKey) => (_prefs.getStringList(_dismissedTipsKey) ?? const []).contains(tipKey);

  Future<void> dismissTip(String tipKey) async {
    final set = <String>{...(_prefs.getStringList(_dismissedTipsKey) ?? const []), tipKey};
    await _prefs.setStringList(_dismissedTipsKey, List<String>.from(set));
  }

  // Phase 19-21 Preferences
  String getChatBubbleStyle() => _prefs.getString(_chatBubbleStyleKey) ?? 'rounded';

  Future<void> setChatBubbleStyle(String style) async {
    await _prefs.setString(_chatBubbleStyleKey, style);
    vesecChatAppearanceVersion.value++;
  }

  bool isChatGradientSent() => _prefs.getBool(_chatGradientSentKey) ?? true;

  Future<void> setChatGradientSent(bool value) async {
    await _prefs.setBool(_chatGradientSentKey, value);
    vesecChatAppearanceVersion.value++;
  }

  String getChatBackgroundStyle() => _prefs.getString(_chatBackgroundStyleKey) ?? 'plain';

  Future<void> setChatBackgroundStyle(String style) async {
    await _prefs.setString(_chatBackgroundStyleKey, style);
    vesecChatAppearanceVersion.value++;
  }

  String getChatDensity() => _prefs.getString(_chatDensityKey) ?? 'cozy';

  Future<void> setChatDensity(String density) async {
    await _prefs.setString(_chatDensityKey, density);
    vesecChatAppearanceVersion.value++;
  }

  /// When false (default), chat images/videos use on-demand preview & streaming without auto-saving to Downloads.
  bool getChatMediaAutoDownload() => _prefs.getBool('ls_chat_media_auto_download_v1') ?? false;

  Future<void> setChatMediaAutoDownload(bool value) async {
    await _prefs.setBool('ls_chat_media_auto_download_v1', value);
  }

  /// When true (default), VeSec displays a confirmation dialog before permanently deleting chat media or cache.
  bool getConfirmBeforePermanentDelete() => _prefs.getBool('ls_confirm_before_perm_delete_v1') ?? true;

  Future<void> setConfirmBeforePermanentDelete(bool value) async {
    await _prefs.setBool('ls_confirm_before_perm_delete_v1', value);
  }

  // Granular Media & File Open Behavior preferences (default: true = In-App, false = External App)
  bool getOpenAudioInApp() => _prefs.getBool('ls_open_audio_in_app_v1') ?? true;
  Future<void> setOpenAudioInApp(bool value) => _prefs.setBool('ls_open_audio_in_app_v1', value);

  bool getOpenImagesInApp() => _prefs.getBool('ls_open_images_in_app_v1') ?? true;
  Future<void> setOpenImagesInApp(bool value) => _prefs.setBool('ls_open_images_in_app_v1', value);

  bool getOpenVideosInApp() => _prefs.getBool('ls_open_videos_in_app_v1') ?? true;
  Future<void> setOpenVideosInApp(bool value) => _prefs.setBool('ls_open_videos_in_app_v1', value);

  bool getOpenPdfInApp() => _prefs.getBool('ls_open_pdf_in_app_v1') ?? true;
  Future<void> setOpenPdfInApp(bool value) => _prefs.setBool('ls_open_pdf_in_app_v1', value);

  bool getOpenCodeTextInApp() => _prefs.getBool('ls_open_code_text_in_app_v1') ?? true;
  Future<void> setOpenCodeTextInApp(bool value) => _prefs.setBool('ls_open_code_text_in_app_v1', value);

  bool getOpenZipInApp() => _prefs.getBool('ls_open_zip_in_app_v1') ?? true;
  Future<void> setOpenZipInApp(bool value) => _prefs.setBool('ls_open_zip_in_app_v1', value);

  bool getOpenLinksInApp() => _prefs.getBool('ls_open_links_in_app_v1') ?? true;
  Future<void> setOpenLinksInApp(bool value) => _prefs.setBool('ls_open_links_in_app_v1', value);

  Future<void> setAllOpenInApp(bool value) async {
    await setOpenAudioInApp(value);
    await setOpenImagesInApp(value);
    await setOpenVideosInApp(value);
    await setOpenPdfInApp(value);
    await setOpenCodeTextInApp(value);
    await setOpenZipInApp(value);
    await setOpenLinksInApp(value);
  }

  // Custom chat bubble colors (null = theme default)
  int? getChatSentBubbleColor() => _prefs.getInt('ls_chat_sent_color_v1');

  Future<void> setChatSentBubbleColor(int? argb) async {
    if (argb == null) {
      await _prefs.remove('ls_chat_sent_color_v1');
    } else {
      await _prefs.setInt('ls_chat_sent_color_v1', argb);
    }
    vesecChatAppearanceVersion.value++;
  }

  int? getChatSentBubbleColor2() => _prefs.getInt('ls_chat_sent_color2_v1');

  Future<void> setChatSentBubbleColor2(int? argb) async {
    if (argb == null) {
      await _prefs.remove('ls_chat_sent_color2_v1');
    } else {
      await _prefs.setInt('ls_chat_sent_color2_v1', argb);
    }
    vesecChatAppearanceVersion.value++;
  }

  int? getChatRecvBubbleColor() => _prefs.getInt('ls_chat_recv_color_v1');

  Future<void> setChatRecvBubbleColor(int? argb) async {
    if (argb == null) {
      await _prefs.remove('ls_chat_recv_color_v1');
    } else {
      await _prefs.setInt('ls_chat_recv_color_v1', argb);
    }
    vesecChatAppearanceVersion.value++;
  }

  int? getChatBubbleTextAccent() => _prefs.getInt('ls_chat_text_accent_v1');

  Future<void> setChatBubbleTextAccent(int? argb) async {
    if (argb == null) {
      await _prefs.remove('ls_chat_text_accent_v1');
    } else {
      await _prefs.setInt('ls_chat_text_accent_v1', argb);
    }
    vesecChatAppearanceVersion.value++;
  }

  Future<void> resetChatAppearanceColors() async {
    await _prefs.remove('ls_chat_sent_color_v1');
    await _prefs.remove('ls_chat_sent_color2_v1');
    await _prefs.remove('ls_chat_recv_color_v1');
    await _prefs.remove('ls_chat_text_accent_v1');
    vesecChatAppearanceVersion.value++;
  }

  // Independent chat background mode settings
  int? getChatBgSolidColor() => _prefs.getInt('ls_chat_bg_solid_color_v1');

  Future<void> setChatBgSolidColor(int? argb) async {
    if (argb == null) {
      await _prefs.remove('ls_chat_bg_solid_color_v1');
    } else {
      await _prefs.setInt('ls_chat_bg_solid_color_v1', argb);
    }
    vesecChatAppearanceVersion.value++;
  }

  int? getChatBgGradStart() => _prefs.getInt('ls_chat_bg_grad_start_v1');

  Future<void> setChatBgGradStart(int? argb) async {
    if (argb == null) {
      await _prefs.remove('ls_chat_bg_grad_start_v1');
    } else {
      await _prefs.setInt('ls_chat_bg_grad_start_v1', argb);
    }
    vesecChatAppearanceVersion.value++;
  }

  int? getChatBgGradEnd() => _prefs.getInt('ls_chat_bg_grad_end_v1');

  Future<void> setChatBgGradEnd(int? argb) async {
    if (argb == null) {
      await _prefs.remove('ls_chat_bg_grad_end_v1');
    } else {
      await _prefs.setInt('ls_chat_bg_grad_end_v1', argb);
    }
    vesecChatAppearanceVersion.value++;
  }

  String getChatBgGradAngle() => _prefs.getString('ls_chat_bg_grad_angle_v1') ?? 'vertical';

  Future<void> setChatBgGradAngle(String angle) async {
    await _prefs.setString('ls_chat_bg_grad_angle_v1', angle);
    vesecChatAppearanceVersion.value++;
  }

  double getChatDoodleOpacity() => (_prefs.getDouble('ls_chat_doodle_opacity_v1') ?? 0.08).clamp(0.02, 0.30);

  Future<void> setChatDoodleOpacity(double opacity) async {
    await _prefs.setDouble('ls_chat_doodle_opacity_v1', opacity.clamp(0.02, 0.30));
    vesecChatAppearanceVersion.value++;
  }

  String? getChatWallpaperPath() => _prefs.getString('ls_chat_wallpaper_path_v1');

  Future<void> setChatWallpaperPath(String? path) async {
    if (path == null || path.isEmpty) {
      await _prefs.remove('ls_chat_wallpaper_path_v1');
    } else {
      await _prefs.setString('ls_chat_wallpaper_path_v1', path);
    }
    vesecChatAppearanceVersion.value++;
  }

  double getChatWallpaperDim() => (_prefs.getDouble('ls_chat_wallpaper_dim_v1') ?? 0.45).clamp(0.0, 0.85);

  Future<void> setChatWallpaperDim(double dim) async {
    await _prefs.setDouble('ls_chat_wallpaper_dim_v1', dim.clamp(0.0, 0.85));
    vesecChatAppearanceVersion.value++;
  }

  double getChatWallpaperBlur() => (_prefs.getDouble('ls_chat_wallpaper_blur_v1') ?? 0.0).clamp(0.0, 20.0);

  Future<void> setChatWallpaperBlur(double blur) async {
    await _prefs.setDouble('ls_chat_wallpaper_blur_v1', blur.clamp(0.0, 20.0));
    vesecChatAppearanceVersion.value++;
  }

  String? getChatRoomsJson() => _prefs.getString(_chatRoomsJsonKey);

  Future<void> setChatRoomsJson(String value) async => _prefs.setString(_chatRoomsJsonKey, value);

  String? getPinnedChatMessagesJson() => _prefs.getString(_pinnedChatMessagesJsonKey);

  Future<void> setPinnedChatMessagesJson(String value) async => _prefs.setString(_pinnedChatMessagesJsonKey, value);

  Set<String> getLockedChatPeers() => (_prefs.getStringList('ls_locked_chat_peers_v1') ?? const []).toSet();

  bool isChatLocked(String peerId) => getLockedChatPeers().contains(peerId);

  Future<void> setChatLocked(String peerId, bool locked) async {
    final set = getLockedChatPeers();
    if (locked) {
      set.add(peerId);
    } else {
      set.remove(peerId);
    }
    await _prefs.setStringList('ls_locked_chat_peers_v1', List<String>.from(set));
  }

  Map<String, int> getChatUnreadCounts() {
    final raw = _prefs.getString('ls_chat_unread_counts_v1');
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0));
    } catch (_) {
      return {};
    }
  }

  Future<void> setChatUnreadCount(String peerId, int count) async {
    final map = getChatUnreadCounts();
    if (count <= 0) {
      map.remove(peerId);
    } else {
      map[peerId] = count;
    }
    await _prefs.setString('ls_chat_unread_counts_v1', jsonEncode(map));
  }

  // Phase 23-25 Preferences
  double getGlobalUiScale() => _prefs.getDouble(_globalUiScaleKey) ?? 1.0;

  Future<void> setGlobalUiScale(double scale) async => _prefs.setDouble(_globalUiScaleKey, scale);

  bool isBlurInRecents() => _prefs.getBool(_blurInRecentsKey) ?? false;

  Future<void> setBlurInRecents(bool value) async => _prefs.setBool(_blurInRecentsKey, value);

  String getSelectedAppIcon() => _prefs.getString(_selectedAppIconKey) ?? 'default';

  Future<void> setSelectedAppIcon(String icon) async => _prefs.setString(_selectedAppIconKey, icon);

  bool isScheduledAmoledEnabled() => _prefs.getBool(_scheduledAmoledEnabledKey) ?? false;

  Future<void> setScheduledAmoledEnabled(bool value) async => _prefs.setBool(_scheduledAmoledEnabledKey, value);

  bool isRamOnlyTempMode() => _prefs.getBool(_ramOnlyTempModeKey) ?? false;

  Future<void> setRamOnlyTempMode(bool value) async => _prefs.setBool(_ramOnlyTempModeKey, value);

  int getLowBatteryStopPercent() => _prefs.getInt(_lowBatteryStopPercentKey) ?? 10;

  Future<void> setLowBatteryStopPercent(int pct) async => _prefs.setInt(_lowBatteryStopPercentKey, pct.clamp(5, 30));

  // Phase 26 Preferences
  String getConflictSuffixStyle() => _prefs.getString(_conflictSuffixStyleKey) ?? 'number';

  Future<void> setConflictSuffixStyle(String style) async => _prefs.setString(_conflictSuffixStyleKey, style);

  String getTimestampFormat() => _prefs.getString(_timestampFormatKey) ?? 'exact24';

  Future<void> setTimestampFormat(String format) async {
    await _prefs.setString(_timestampFormatKey, format);
    vesecChatAppearanceVersion.value++;
  }

  bool isSecureWipeEnabled() => _prefs.getBool(_secureWipeEnabledKey) ?? true;

  Future<void> setSecureWipeEnabled(bool value) async => _prefs.setBool(_secureWipeEnabledKey, value);

  bool isThermalGuardEnabled() => _prefs.getBool(_thermalGuardEnabledKey) ?? true;

  Future<void> setThermalGuardEnabled(bool value) async => _prefs.setBool(_thermalGuardEnabledKey, value);

  // Phase 27-29 Preferences
  int getDailySentBytes() => _prefs.getInt(_dailySentBytesKey) ?? 0;

  Future<void> setDailySentBytes(int bytes) async => _prefs.setInt(_dailySentBytesKey, bytes);

  int getDailyReceivedBytes() => _prefs.getInt(_dailyReceivedBytesKey) ?? 0;

  Future<void> setDailyReceivedBytes(int bytes) async => _prefs.setInt(_dailyReceivedBytesKey, bytes);

  String getDailyCounterDate() => _prefs.getString(_dailyCounterDateKey) ?? '';

  Future<void> setDailyCounterDate(String date) async => _prefs.setString(_dailyCounterDateKey, date);

  String getAlertTone() => _prefs.getString(_alertToneKey) ?? 'default';

  Future<void> setAlertTone(String tone) async => _prefs.setString(_alertToneKey, tone);

  bool isStartMinimizedToTray() => _prefs.getBool(_startMinimizedToTrayKey) ?? false;

  Future<void> setStartMinimizedToTray(bool value) async => _prefs.setBool(_startMinimizedToTrayKey, value);

  int getAutoHideStalePeersMinutes() => _prefs.getInt(_autoHideStalePeersMinKey) ?? 5;

  Future<void> setAutoHideStalePeersMinutes(int min) async => _prefs.setInt(_autoHideStalePeersMinKey, min);

  String? getHistoryNotesJson() => _prefs.getString(_historyNotesJsonKey);

  Future<void> setHistoryNotesJson(String value) async => _prefs.setString(_historyNotesJsonKey, value);

  String getWindowsPostReceiveHook() => _prefs.getString(_windowsPostReceiveHookKey) ?? '';

  Future<void> setWindowsPostReceiveHook(String cmd) async => _prefs.setString(_windowsPostReceiveHookKey, cmd);

  bool isHideFileExtensions() => _prefs.getBool(_hideFileExtensionsKey) ?? false;

  Future<void> setHideFileExtensions(bool value) async => _prefs.setBool(_hideFileExtensionsKey, value);

  bool isEphemeralTransferMode() => _prefs.getBool(_ephemeralTransferModeKey) ?? false;

  Future<void> setEphemeralTransferMode(bool value) async => _prefs.setBool(_ephemeralTransferModeKey, value);

  List<String> getStarredHistoryIds() => _prefs.getStringList(_starredHistoryIdsKey) ?? const [];

  Future<void> toggleStarredHistoryId(String id) async {
    final list = List<String>.from(getStarredHistoryIds());
    if (list.contains(id)) {
      list.remove(id);
    } else {
      list.add(id);
    }
    await _prefs.setStringList(_starredHistoryIdsKey, list);
  }

  bool isVesecOnboardingShown() => _prefs.getBool('ls_vesec_onboarding_shown_v1') ?? false;

  Future<void> setVesecOnboardingShown(bool value) async => _prefs.setBool('ls_vesec_onboarding_shown_v1', value);

  int getLastUpdateCheckMs() => _prefs.getInt('ls_last_update_check_ms') ?? 0;

  Future<void> setLastUpdateCheckMs(int value) async => _prefs.setInt('ls_last_update_check_ms', value);

  String? getDismissedUpdateVersion() => _prefs.getString('ls_dismissed_update_version');

  Future<void> setDismissedUpdateVersion(String? value) async {
    if (value == null) {
      await _prefs.remove('ls_dismissed_update_version');
    } else {
      await _prefs.setString('ls_dismissed_update_version', value);
    }
  }

  List<String> getAlwaysTrustedPeerIds() => _prefs.getStringList('ls_always_trusted_peer_ids') ?? const [];

  bool isPeerAlwaysTrusted(String fingerprint) {
    if (fingerprint.isEmpty) return false;
    return getAlwaysTrustedPeerIds().contains(fingerprint);
  }

  Future<void> setPeerAlwaysTrusted(String fingerprint, bool trusted) async {
    if (fingerprint.isEmpty) return;
    final list = List<String>.from(getAlwaysTrustedPeerIds());
    if (trusted) {
      if (!list.contains(fingerprint)) {
        list.add(fingerprint);
      }
    } else {
      list.remove(fingerprint);
    }
    await _prefs.setStringList('ls_always_trusted_peer_ids', list);
  }

  bool isSettingsSectionExpanded(String sectionKey, {bool defaultValue = true}) => _prefs.getBool('ls_settings_expanded_$sectionKey') ?? defaultValue;

  Future<void> setSettingsSectionExpanded(String sectionKey, bool expanded) async {
    await _prefs.setBool('ls_settings_expanded_$sectionKey', expanded);
  }

  bool isQuickSendToolsExpanded() => _prefs.getBool('ls_quick_send_tools_expanded_v1') ?? false;

  Future<void> setQuickSendToolsExpanded(bool expanded) async {
    await _prefs.setBool('ls_quick_send_tools_expanded_v1', expanded);
  }

  String? getPendingOutboxJson() => _prefs.getString('ls_chat_pending_outbox_v1');

  Future<void> setPendingOutboxJson(String json) async {
    await _prefs.setString('ls_chat_pending_outbox_v1', json);
  }

  String? getSelfAvatarBase64() => _prefs.getString('ls_self_avatar_b64_v1');

  Future<void> setSelfAvatarBase64(String? b64) async {
    if (b64 == null || b64.isEmpty) {
      await _prefs.remove('ls_self_avatar_b64_v1');
    } else {
      await _prefs.setString('ls_self_avatar_b64_v1', b64);
    }
  }

  String? getPeerAvatarsJson() => _prefs.getString('ls_peer_avatars_map_v1');

  Future<void> setPeerAvatarsJson(String json) async {
    await _prefs.setString('ls_peer_avatars_map_v1', json);
  }

  // AI Assistant (BYOK & Local Models — API keys are stored locally only and excluded from JSON backups).
  String getAiProvider() => _prefs.getString('ls_ai_provider_v1') ?? 'gemini';

  Future<void> setAiProvider(String provider) async {
    await _prefs.setString('ls_ai_provider_v1', provider);
  }

  String getAiApiKey(String provider) => _prefs.getString('ls_ai_key_${provider}_v1') ?? '';

  Future<void> setAiApiKey(String provider, String key) async {
    if (key.trim().isEmpty) {
      await _prefs.remove('ls_ai_key_${provider}_v1');
    } else {
      await _prefs.setString('ls_ai_key_${provider}_v1', key.trim());
    }
  }

  String getAiModel(String provider) => _prefs.getString('ls_ai_model_${provider}_v1') ?? '';

  Future<void> setAiModel(String provider, String model) async {
    await _prefs.setString('ls_ai_model_${provider}_v1', model.trim());
  }

  String getAiBaseUrl(String provider) => _prefs.getString('ls_ai_url_${provider}_v1') ?? '';

  Future<void> setAiBaseUrl(String provider, String url) async {
    await _prefs.setString('ls_ai_url_${provider}_v1', url.trim());
  }

  String getTranslateTargetLang() => _prefs.getString('ls_translate_target_lang_v1') ?? 'ar';

  Future<void> setTranslateTargetLang(String lang) async {
    await _prefs.setString('ls_translate_target_lang_v1', lang);
  }

  String getTranslationMode() => _prefs.getString('ls_translation_mode_v1') ?? 'online';

  Future<void> setTranslationMode(String mode) async {
    await _prefs.setString('ls_translation_mode_v1', mode);
  }

  String getAiConversationsJson() => _prefs.getString('ls_ai_conversations_v1') ?? '';

  Future<void> setAiConversationsJson(String json) async {
    await _prefs.setString('ls_ai_conversations_v1', json);
  }

  static const int defaultAiDailyLimit = 100000;
  static const int defaultAiWeeklyLimit = 500000;

  int getAiDailyTokenLimit() => _prefs.getInt('ls_ai_daily_limit_v1') ?? defaultAiDailyLimit;

  Future<void> setAiDailyTokenLimit(int limit) async {
    await _prefs.setInt('ls_ai_daily_limit_v1', limit.clamp(1000, 100000000));
  }

  int getAiWeeklyTokenLimit() => _prefs.getInt('ls_ai_weekly_limit_v1') ?? defaultAiWeeklyLimit;

  Future<void> setAiWeeklyTokenLimit(int limit) async {
    await _prefs.setInt('ls_ai_weekly_limit_v1', limit.clamp(1000, 500000000));
  }

  void _ensureAiUsageWindows() {
    final now = DateTime.now();
    final dailyResetMs = _prefs.getInt('ls_ai_daily_reset_ms_v1') ?? 0;
    if (dailyResetMs <= now.millisecondsSinceEpoch) {
      final nextDay = DateTime(now.year, now.month, now.day + 1);
      unawaited(_prefs.setInt('ls_ai_daily_used_v1', 0));
      unawaited(_prefs.setInt('ls_ai_daily_reset_ms_v1', nextDay.millisecondsSinceEpoch));
    }
    final weeklyResetMs = _prefs.getInt('ls_ai_weekly_reset_ms_v1') ?? 0;
    if (weeklyResetMs <= now.millisecondsSinceEpoch) {
      final nextWeek = DateTime(now.year, now.month, now.day).add(const Duration(days: 7));
      unawaited(_prefs.setInt('ls_ai_weekly_used_v1', 0));
      unawaited(_prefs.setInt('ls_ai_weekly_reset_ms_v1', nextWeek.millisecondsSinceEpoch));
    }
  }

  ({int dailyUsed, int dailyLimit, int dailyResetMs, int weeklyUsed, int weeklyLimit, int weeklyResetMs}) getAiUsageStats() {
    _ensureAiUsageWindows();
    final now = DateTime.now();
    return (
      dailyUsed: _prefs.getInt('ls_ai_daily_used_v1') ?? 0,
      dailyLimit: getAiDailyTokenLimit(),
      dailyResetMs: _prefs.getInt('ls_ai_daily_reset_ms_v1') ?? DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch,
      weeklyUsed: _prefs.getInt('ls_ai_weekly_used_v1') ?? 0,
      weeklyLimit: getAiWeeklyTokenLimit(),
      weeklyResetMs: _prefs.getInt('ls_ai_weekly_reset_ms_v1') ?? DateTime(now.year, now.month, now.day + 7).millisecondsSinceEpoch,
    );
  }

  Future<void> recordAiTokenUsage(int tokens) async {
    if (tokens <= 0) return;
    _ensureAiUsageWindows();
    final d = (_prefs.getInt('ls_ai_daily_used_v1') ?? 0) + tokens;
    final w = (_prefs.getInt('ls_ai_weekly_used_v1') ?? 0) + tokens;
    await _prefs.setInt('ls_ai_daily_used_v1', d);
    await _prefs.setInt('ls_ai_weekly_used_v1', w);
  }

  Future<void> resetAiUsageStats() async {
    final now = DateTime.now();
    await _prefs.setInt('ls_ai_daily_used_v1', 0);
    await _prefs.setInt('ls_ai_weekly_used_v1', 0);
    await _prefs.setInt('ls_ai_daily_reset_ms_v1', DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch);
    await _prefs.setInt('ls_ai_weekly_reset_ms_v1', DateTime(now.year, now.month, now.day + 7).millisecondsSinceEpoch);
  }

  Future<void> setPendingUpdate({
    required String targetVersion,
    required int targetVersionCode,
    required int fromVersionCode,
  }) async {
    await _prefs.setString('ls_pending_update_version_v1', targetVersion);
    await _prefs.setInt('ls_pending_update_target_code_v1', targetVersionCode);
    await _prefs.setInt('ls_pending_update_from_code_v1', fromVersionCode);
  }

  ({String targetVersion, int targetVersionCode, int fromVersionCode})? getPendingUpdate() {
    final ver = _prefs.getString('ls_pending_update_version_v1');
    if (ver == null || ver.isEmpty) return null;
    return (
      targetVersion: ver,
      targetVersionCode: _prefs.getInt('ls_pending_update_target_code_v1') ?? 0,
      fromVersionCode: _prefs.getInt('ls_pending_update_from_code_v1') ?? 0,
    );
  }

  Future<void> clearPendingUpdate() async {
    await _prefs.remove('ls_pending_update_version_v1');
    await _prefs.remove('ls_pending_update_target_code_v1');
    await _prefs.remove('ls_pending_update_from_code_v1');
  }

  Future<void> clear() async {
    await _prefs.clear();
  }
}

/// Live UI/font scale factor (clamped to `0.80..1.30`) persisted via [PersistenceService].
final globalUiScaleProvider = NotifierProvider<GlobalUiScaleService, double>((ref) {
  return GlobalUiScaleService(ref.read(persistenceProvider));
});

class GlobalUiScaleService extends PureNotifier<double> {
  final PersistenceService _persistence;

  GlobalUiScaleService(this._persistence);

  @override
  double init() => _persistence.getGlobalUiScale().clamp(0.80, 1.30).toDouble();

  Future<void> setScale(double value) async {
    final clamped = value.clamp(0.80, 1.30).toDouble();
    await _persistence.setGlobalUiScale(clamped);
    state = clamped;
  }
}
