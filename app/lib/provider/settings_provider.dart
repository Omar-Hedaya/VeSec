import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/color_mode.dart';
import 'package:localsend_app/model/persistence/quick_save_mode.dart';
import 'package:localsend_app/model/send_mode.dart';
import 'package:localsend_app/model/state/settings_state.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/window_dimensions_provider.dart';
import 'package:localsend_app/util/file_sort_helper.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_isolates/isolate.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:window_manager/window_manager.dart';

final _listEq = const ListEquality().equals;

final settingsProvider = NotifierProvider<SettingsService, SettingsState>(
  (ref) {
    return SettingsService(ref.read(persistenceProvider));
  },
  onChanged: (_, next, ref) {
    final syncState = ref.read(parentIsolateProvider).syncState;
    if (_listEq(syncState.networkWhitelist, next.networkWhitelist) &&
        _listEq(syncState.networkBlacklist, next.networkBlacklist) &&
        syncState.multicastGroup == next.multicastGroup &&
        syncState.discoveryTimeout == next.discoveryTimeout) {
      return;
    }

    ref
        .redux(parentIsolateProvider)
        .dispatch(
          IsolateSyncSettingsAction(
            networkWhitelist: next.networkWhitelist,
            networkBlacklist: next.networkBlacklist,
            multicastGroup: next.multicastGroup,
            discoveryTimeout: next.discoveryTimeout,
          ),
        );
  },
);

class SettingsService extends PureNotifier<SettingsState> {
  final PersistenceService _persistence;

  SettingsService(this._persistence);

  @override
  SettingsState init() => SettingsState(
    showToken: _persistence.getShowToken(),
    alias: _persistence.getAlias(),
    theme: _persistence.getTheme(),
    colorMode: _persistence.getColorMode(),
    customColor: _persistence.getCustomColor(),
    locale: _persistence.getLocale(),
    port: _persistence.getPort(),
    networkWhitelist: _persistence.getNetworkWhitelist(),
    networkBlacklist: _persistence.getNetworkBlacklist(),
    multicastGroup: _persistence.getMulticastGroup(),
    destination: _persistence.getDestination(),
    saveToGallery: _persistence.isSaveToGallery(),
    saveToHistory: _persistence.isSaveToHistory(),
    quickSave: _persistence.getQuickSave() == QuickSaveMode.on,
    quickSaveFromFavorites: _persistence.getQuickSave() == QuickSaveMode.paired,
    receivePin: _persistence.getReceivePin(),
    autoFinish: _persistence.isAutoFinish(),
    minimizeToTray: _persistence.isMinimizeToTray(),
    https: _persistence.isHttps(),
    sendMode: _persistence.getSendMode(),
    saveWindowPlacement: _persistence.getSaveWindowPlacement(),
    alwaysOnTop: _persistence.getAlwaysOnTop(),
    enableAnimations: _persistence.getEnableAnimations(),
    deviceType: _persistence.getDeviceType(),
    deviceModel: _persistence.getDeviceModel(),
    shareViaLinkAutoAccept: _persistence.getShareViaLinkAutoAccept(),
    receiveViaLinkAutoAccept: _persistence.getReceiveViaLinkAutoAccept(),
    createChecksums: _persistence.getCreateChecksums(),
    verifyChecksums: _persistence.getVerifyChecksums(),
    sortFilesByType: _persistence.isSortFilesByType(),
    warnBeforeAutoAcceptApk: _persistence.isWarnBeforeAutoAcceptApk(),
    defaultStartTab: _persistence.getDefaultStartTab(),
    stripExifMetadata: _persistence.isStripExifMetadata(),
    convertModernImagesToJpg: _persistence.isConvertModernImagesToJpg(),
    arabicFontFamily: _persistence.getArabicFontFamily(),
    favoritesOnlyMode: _persistence.isFavoritesOnlyMode(),
    autoZipFolders: _persistence.isAutoZipFolders(),
    incomingRequestSound: _persistence.isIncomingRequestSound(),
    transferCompleteSound: _persistence.isTransferCompleteSound(),
    maxConcurrentTransfers: _persistence.getMaxConcurrentTransfers(),
    skipChecksumForLargeFiles: _persistence.isSkipChecksumForLargeFiles(),
    forceIpv4: _persistence.isForceIpv4(),
    maxTransferSpeedMbps: _persistence.getMaxTransferSpeedMbps(),
    autoCopyTextFromFavorites: _persistence.isAutoCopyTextFromFavorites(),
    autoOpenUrlsFromFavorites: _persistence.isAutoOpenUrlsFromFavorites(),
    duplicateConflictStrategy: _persistence.getDuplicateConflictStrategy(),
    enableHaptics: _persistence.isEnableHaptics(),
    notificationPrivacyMode: _persistence.isNotificationPrivacyMode(),
    autoStopServerMinutes: _persistence.getAutoStopServerMinutes(),
    receiveOnceMode: _persistence.isReceiveOnceMode(),
    discoveryTimeout: _persistence.getDiscoveryTimeout(),
    advancedSettings: _persistence.getAdvancedSettingsEnabled(),
  );

  Future<void> setAlias(String alias) async {
    await _persistence.setAlias(alias);
    state = state.copyWith(
      alias: alias,
    );
  }

  Future<void> setTheme(ThemeMode theme) async {
    await _persistence.setTheme(theme);
    state = state.copyWith(
      theme: theme,
    );
  }

  Future<void> setColorMode(ColorMode mode) async {
    await _persistence.setColorMode(mode);
    state = state.copyWith(
      colorMode: mode,
    );
  }

  Future<void> setCustomColor(Color color) async {
    await _persistence.setCustomColor(color);
    state = state.copyWith(
      customColor: color,
    );
  }

  Future<void> setAdvancedSettingsEnabled(bool isEnabled) async {
    await _persistence.setAdvancedSettingsEnabled(isEnabled);
    state = state.copyWith(
      advancedSettings: isEnabled,
    );
  }

  Future<void> setLocale(AppLocale? locale) async {
    await _persistence.setLocale(locale);
    state = state.copyWith(
      locale: locale,
    );
  }

  Future<void> setPort(int port) async {
    await _persistence.setPort(port);
    state = state.copyWith(
      port: port,
    );
  }

  Future<void> setNetworkWhitelist(List<String>? whitelist) async {
    await _persistence.setNetworkWhitelist(whitelist);
    state = state.copyWith(
      networkWhitelist: whitelist,
    );
  }

  Future<void> setNetworkBlacklist(List<String>? blacklist) async {
    await _persistence.setNetworkBlacklist(blacklist);
    state = state.copyWith(
      networkBlacklist: blacklist,
    );
  }

  Future<void> setDiscoveryTimeout(int timeout) async {
    await _persistence.setDiscoveryTimeout(timeout);
    state = state.copyWith(
      discoveryTimeout: timeout,
    );
  }

  Future<void> setMulticastGroup(String group) async {
    await _persistence.setMulticastGroup(group);
    state = state.copyWith(
      multicastGroup: group,
    );
  }

  Future<void> setDestination(String? destination) async {
    final resolved = (destination != null && destination.trim().isNotEmpty) ? resolveVeSecRootPath(destination) : null;
    if (resolved != null) {
      await ensureVeSecSubfolders(resolved);
    }
    await _persistence.setDestination(resolved);
    state = state.copyWith(
      destination: resolved,
    );
  }

  Future<void> setSaveToGallery(bool saveToGallery) async {
    await _persistence.setSaveToGallery(saveToGallery);
    state = state.copyWith(
      saveToGallery: saveToGallery,
    );
  }

  Future<void> setSaveToHistory(bool saveToHistory) async {
    await _persistence.setSaveToHistory(saveToHistory);
    state = state.copyWith(
      saveToHistory: saveToHistory,
    );
  }

  Future<void> setQuickSave(bool quickSave) async {
    final old = _persistence.getQuickSave();
    final QuickSaveMode mode;
    if (quickSave) {
      mode = QuickSaveMode.on;
    } else {
      mode = old == QuickSaveMode.on ? QuickSaveMode.off : old;
    }
    await _setQuickSaveMode(mode);
  }

  Future<void> setQuickSaveFromFavorites(bool quickSaveFromFavorites) async {
    final old = _persistence.getQuickSave();
    final QuickSaveMode mode;
    if (quickSaveFromFavorites) {
      mode = QuickSaveMode.paired;
    } else {
      mode = old == QuickSaveMode.paired ? QuickSaveMode.off : old;
    }
    await _setQuickSaveMode(mode);
  }

  Future<void> _setQuickSaveMode(QuickSaveMode mode) async {
    await _persistence.setQuickSave(mode);
    state = state.copyWith(
      quickSave: mode == QuickSaveMode.on,
      quickSaveFromFavorites: mode == QuickSaveMode.paired,
    );
  }

  Future<void> setReceivePin(String? receivePin) async {
    await _persistence.setReceivePin(receivePin);
    state = state.copyWith(
      receivePin: receivePin,
    );
  }

  Future<void> setAutoFinish(bool autoFinish) async {
    await _persistence.setAutoFinish(autoFinish);
    state = state.copyWith(
      autoFinish: autoFinish,
    );
  }

  Future<void> setMinimizeToTray(bool minimizeToTray) async {
    await _persistence.setMinimizeToTray(minimizeToTray);
    state = state.copyWith(
      minimizeToTray: minimizeToTray,
    );
  }

  Future<void> setHttps(bool https) async {
    await _persistence.setHttps(https);
    state = state.copyWith(
      https: https,
    );
  }

  Future<void> setSendMode(SendMode mode) async {
    await _persistence.setSendMode(mode);
    state = state.copyWith(
      sendMode: mode,
    );
  }

  Future<void> setSaveWindowPlacement(bool savePlacement) async {
    await WindowDimensionsController(_persistence).configureWindowFrameAutosave(enabled: savePlacement);
    await _persistence.setSaveWindowPlacement(savePlacement);
    state = state.copyWith(
      saveWindowPlacement: savePlacement,
    );
  }

  Future<void> setAlwaysOnTop(bool alwaysOnTop) async {
    if (!checkPlatformIsNotWaylandDesktop()) return;
    if (checkPlatformIsDesktop()) {
      await windowManager.setAlwaysOnTop(alwaysOnTop);
    }
    await _persistence.setAlwaysOnTop(alwaysOnTop);
    state = state.copyWith(alwaysOnTop: alwaysOnTop);
  }

  Future<void> setEnableAnimations(bool enableAnimations) async {
    await _persistence.setEnableAnimations(enableAnimations);
    state = state.copyWith(
      enableAnimations: enableAnimations,
    );
  }

  Future<void> setDeviceType(DeviceType deviceType) async {
    await _persistence.setDeviceType(deviceType);
    state = state.copyWith(
      deviceType: deviceType,
    );
  }

  Future<void> setDeviceModel(String deviceModel) async {
    await _persistence.setDeviceModel(deviceModel);
    state = state.copyWith(
      deviceModel: deviceModel,
    );
  }

  Future<void> setShareViaLinkAutoAccept(bool shareViaLinkAutoAccept) async {
    await _persistence.setShareViaLinkAutoAccept(shareViaLinkAutoAccept);

    state = state.copyWith(
      shareViaLinkAutoAccept: shareViaLinkAutoAccept,
    );
  }

  Future<void> setReceiveViaLinkAutoAccept(bool receiveViaLinkAutoAccept) async {
    await _persistence.setReceiveViaLinkAutoAccept(receiveViaLinkAutoAccept);

    state = state.copyWith(
      receiveViaLinkAutoAccept: receiveViaLinkAutoAccept,
    );
  }

  Future<void> setCreateChecksums(bool createChecksums) async {
    await _persistence.setCreateChecksums(createChecksums);
    state = state.copyWith(
      createChecksums: createChecksums,
    );
  }

  Future<void> setVerifyChecksums(bool verifyChecksums) async {
    await _persistence.setVerifyChecksums(verifyChecksums);
    state = state.copyWith(
      verifyChecksums: verifyChecksums,
    );
  }

  Future<void> setSortFilesByType(bool sortFilesByType) async {
    await _persistence.setSortFilesByType(sortFilesByType);
    state = state.copyWith(
      sortFilesByType: sortFilesByType,
    );
  }

  Future<void> setWarnBeforeAutoAcceptApk(bool warnBeforeAutoAcceptApk) async {
    await _persistence.setWarnBeforeAutoAcceptApk(warnBeforeAutoAcceptApk);
    state = state.copyWith(
      warnBeforeAutoAcceptApk: warnBeforeAutoAcceptApk,
    );
  }

  Future<void> setDefaultStartTab(String defaultStartTab) async {
    await _persistence.setDefaultStartTab(defaultStartTab);
    state = state.copyWith(
      defaultStartTab: defaultStartTab,
    );
  }

  Future<void> setStripExifMetadata(bool stripExifMetadata) async {
    await _persistence.setStripExifMetadata(stripExifMetadata);
    state = state.copyWith(
      stripExifMetadata: stripExifMetadata,
    );
  }

  Future<void> setConvertModernImagesToJpg(bool convertModernImagesToJpg) async {
    await _persistence.setConvertModernImagesToJpg(convertModernImagesToJpg);
    state = state.copyWith(
      convertModernImagesToJpg: convertModernImagesToJpg,
    );
  }

  Future<void> setArabicFontFamily(String arabicFontFamily) async {
    await _persistence.setArabicFontFamily(arabicFontFamily);
    state = state.copyWith(
      arabicFontFamily: arabicFontFamily,
    );
  }

  Future<void> setFavoritesOnlyMode(bool favoritesOnlyMode) async {
    await _persistence.setFavoritesOnlyMode(favoritesOnlyMode);
    state = state.copyWith(
      favoritesOnlyMode: favoritesOnlyMode,
    );
  }

  Future<void> setAutoZipFolders(bool autoZipFolders) async {
    await _persistence.setAutoZipFolders(autoZipFolders);
    state = state.copyWith(
      autoZipFolders: autoZipFolders,
    );
  }

  Future<void> setIncomingRequestSound(bool incomingRequestSound) async {
    await _persistence.setIncomingRequestSound(incomingRequestSound);
    state = state.copyWith(
      incomingRequestSound: incomingRequestSound,
    );
  }

  Future<void> setTransferCompleteSound(bool transferCompleteSound) async {
    await _persistence.setTransferCompleteSound(transferCompleteSound);
    state = state.copyWith(
      transferCompleteSound: transferCompleteSound,
    );
  }

  Future<void> setMaxConcurrentTransfers(int maxConcurrentTransfers) async {
    await _persistence.setMaxConcurrentTransfers(maxConcurrentTransfers);
    state = state.copyWith(
      maxConcurrentTransfers: maxConcurrentTransfers,
    );
  }

  Future<void> setSkipChecksumForLargeFiles(bool skipChecksumForLargeFiles) async {
    await _persistence.setSkipChecksumForLargeFiles(skipChecksumForLargeFiles);
    state = state.copyWith(
      skipChecksumForLargeFiles: skipChecksumForLargeFiles,
    );
  }

  Future<void> setForceIpv4(bool forceIpv4) async {
    await _persistence.setForceIpv4(forceIpv4);
    state = state.copyWith(
      forceIpv4: forceIpv4,
    );
  }

  Future<void> setMaxTransferSpeedMbps(int maxTransferSpeedMbps) async {
    await _persistence.setMaxTransferSpeedMbps(maxTransferSpeedMbps);
    state = state.copyWith(
      maxTransferSpeedMbps: maxTransferSpeedMbps,
    );
  }

  Future<void> setAutoCopyTextFromFavorites(bool value) async {
    await _persistence.setAutoCopyTextFromFavorites(value);
    state = state.copyWith(autoCopyTextFromFavorites: value);
  }

  Future<void> setAutoOpenUrlsFromFavorites(bool value) async {
    await _persistence.setAutoOpenUrlsFromFavorites(value);
    state = state.copyWith(autoOpenUrlsFromFavorites: value);
  }

  Future<void> setDuplicateConflictStrategy(String value) async {
    await _persistence.setDuplicateConflictStrategy(value);
    state = state.copyWith(duplicateConflictStrategy: value);
  }

  Future<void> setEnableHaptics(bool value) async {
    await _persistence.setEnableHaptics(value);
    state = state.copyWith(enableHaptics: value);
  }

  Future<void> setNotificationPrivacyMode(bool value) async {
    await _persistence.setNotificationPrivacyMode(value);
    state = state.copyWith(notificationPrivacyMode: value);
  }

  Future<void> setAutoStopServerMinutes(int value) async {
    await _persistence.setAutoStopServerMinutes(value);
    state = state.copyWith(autoStopServerMinutes: value);
  }

  Future<void> setReceiveOnceMode(bool value) async {
    await _persistence.setReceiveOnceMode(value);
    state = state.copyWith(receiveOnceMode: value);
  }
}
