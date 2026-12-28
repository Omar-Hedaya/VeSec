// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'settings_state.dart';

class SettingsStateMapper extends ClassMapperBase<SettingsState> {
  SettingsStateMapper._();

  static SettingsStateMapper? _instance;
  static SettingsStateMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SettingsStateMapper._());
      DeviceTypeMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'SettingsState';

  static String _$showToken(SettingsState v) => v.showToken;
  static const Field<SettingsState, String> _f$showToken = Field(
    'showToken',
    _$showToken,
  );
  static String _$alias(SettingsState v) => v.alias;
  static const Field<SettingsState, String> _f$alias = Field('alias', _$alias);
  static ThemeMode _$theme(SettingsState v) => v.theme;
  static const Field<SettingsState, ThemeMode> _f$theme = Field(
    'theme',
    _$theme,
  );
  static ColorMode _$colorMode(SettingsState v) => v.colorMode;
  static const Field<SettingsState, ColorMode> _f$colorMode = Field(
    'colorMode',
    _$colorMode,
  );
  static Color _$customColor(SettingsState v) => v.customColor;
  static const Field<SettingsState, Color> _f$customColor = Field(
    'customColor',
    _$customColor,
  );
  static AppLocale? _$locale(SettingsState v) => v.locale;
  static const Field<SettingsState, AppLocale> _f$locale = Field(
    'locale',
    _$locale,
  );
  static int _$port(SettingsState v) => v.port;
  static const Field<SettingsState, int> _f$port = Field('port', _$port);
  static List<String>? _$networkWhitelist(SettingsState v) =>
      v.networkWhitelist;
  static const Field<SettingsState, List<String>> _f$networkWhitelist = Field(
    'networkWhitelist',
    _$networkWhitelist,
  );
  static List<String>? _$networkBlacklist(SettingsState v) =>
      v.networkBlacklist;
  static const Field<SettingsState, List<String>> _f$networkBlacklist = Field(
    'networkBlacklist',
    _$networkBlacklist,
  );
  static String _$multicastGroup(SettingsState v) => v.multicastGroup;
  static const Field<SettingsState, String> _f$multicastGroup = Field(
    'multicastGroup',
    _$multicastGroup,
  );
  static String? _$destination(SettingsState v) => v.destination;
  static const Field<SettingsState, String> _f$destination = Field(
    'destination',
    _$destination,
  );
  static bool _$saveToGallery(SettingsState v) => v.saveToGallery;
  static const Field<SettingsState, bool> _f$saveToGallery = Field(
    'saveToGallery',
    _$saveToGallery,
  );
  static bool _$saveToHistory(SettingsState v) => v.saveToHistory;
  static const Field<SettingsState, bool> _f$saveToHistory = Field(
    'saveToHistory',
    _$saveToHistory,
  );
  static bool _$quickSave(SettingsState v) => v.quickSave;
  static const Field<SettingsState, bool> _f$quickSave = Field(
    'quickSave',
    _$quickSave,
  );
  static bool _$quickSaveFromFavorites(SettingsState v) =>
      v.quickSaveFromFavorites;
  static const Field<SettingsState, bool> _f$quickSaveFromFavorites = Field(
    'quickSaveFromFavorites',
    _$quickSaveFromFavorites,
  );
  static String? _$receivePin(SettingsState v) => v.receivePin;
  static const Field<SettingsState, String> _f$receivePin = Field(
    'receivePin',
    _$receivePin,
  );
  static bool _$autoFinish(SettingsState v) => v.autoFinish;
  static const Field<SettingsState, bool> _f$autoFinish = Field(
    'autoFinish',
    _$autoFinish,
  );
  static bool _$minimizeToTray(SettingsState v) => v.minimizeToTray;
  static const Field<SettingsState, bool> _f$minimizeToTray = Field(
    'minimizeToTray',
    _$minimizeToTray,
  );
  static bool _$https(SettingsState v) => v.https;
  static const Field<SettingsState, bool> _f$https = Field('https', _$https);
  static SendMode _$sendMode(SettingsState v) => v.sendMode;
  static const Field<SettingsState, SendMode> _f$sendMode = Field(
    'sendMode',
    _$sendMode,
  );
  static bool _$saveWindowPlacement(SettingsState v) => v.saveWindowPlacement;
  static const Field<SettingsState, bool> _f$saveWindowPlacement = Field(
    'saveWindowPlacement',
    _$saveWindowPlacement,
  );
  static bool _$alwaysOnTop(SettingsState v) => v.alwaysOnTop;
  static const Field<SettingsState, bool> _f$alwaysOnTop = Field(
    'alwaysOnTop',
    _$alwaysOnTop,
  );
  static bool _$enableAnimations(SettingsState v) => v.enableAnimations;
  static const Field<SettingsState, bool> _f$enableAnimations = Field(
    'enableAnimations',
    _$enableAnimations,
  );
  static DeviceType? _$deviceType(SettingsState v) => v.deviceType;
  static const Field<SettingsState, DeviceType> _f$deviceType = Field(
    'deviceType',
    _$deviceType,
  );
  static String? _$deviceModel(SettingsState v) => v.deviceModel;
  static const Field<SettingsState, String> _f$deviceModel = Field(
    'deviceModel',
    _$deviceModel,
  );
  static bool _$shareViaLinkAutoAccept(SettingsState v) =>
      v.shareViaLinkAutoAccept;
  static const Field<SettingsState, bool> _f$shareViaLinkAutoAccept = Field(
    'shareViaLinkAutoAccept',
    _$shareViaLinkAutoAccept,
  );
  static bool _$receiveViaLinkAutoAccept(SettingsState v) =>
      v.receiveViaLinkAutoAccept;
  static const Field<SettingsState, bool> _f$receiveViaLinkAutoAccept = Field(
    'receiveViaLinkAutoAccept',
    _$receiveViaLinkAutoAccept,
  );
  static bool _$createChecksums(SettingsState v) => v.createChecksums;
  static const Field<SettingsState, bool> _f$createChecksums = Field(
    'createChecksums',
    _$createChecksums,
  );
  static bool _$verifyChecksums(SettingsState v) => v.verifyChecksums;
  static const Field<SettingsState, bool> _f$verifyChecksums = Field(
    'verifyChecksums',
    _$verifyChecksums,
  );
  static bool _$sortFilesByType(SettingsState v) => v.sortFilesByType;
  static const Field<SettingsState, bool> _f$sortFilesByType = Field(
    'sortFilesByType',
    _$sortFilesByType,
  );
  static bool _$warnBeforeAutoAcceptApk(SettingsState v) =>
      v.warnBeforeAutoAcceptApk;
  static const Field<SettingsState, bool> _f$warnBeforeAutoAcceptApk = Field(
    'warnBeforeAutoAcceptApk',
    _$warnBeforeAutoAcceptApk,
  );
  static String _$defaultStartTab(SettingsState v) => v.defaultStartTab;
  static const Field<SettingsState, String> _f$defaultStartTab = Field(
    'defaultStartTab',
    _$defaultStartTab,
  );
  static bool _$stripExifMetadata(SettingsState v) => v.stripExifMetadata;
  static const Field<SettingsState, bool> _f$stripExifMetadata = Field(
    'stripExifMetadata',
    _$stripExifMetadata,
  );
  static bool _$convertModernImagesToJpg(SettingsState v) =>
      v.convertModernImagesToJpg;
  static const Field<SettingsState, bool> _f$convertModernImagesToJpg = Field(
    'convertModernImagesToJpg',
    _$convertModernImagesToJpg,
  );
  static String _$arabicFontFamily(SettingsState v) => v.arabicFontFamily;
  static const Field<SettingsState, String> _f$arabicFontFamily = Field(
    'arabicFontFamily',
    _$arabicFontFamily,
  );
  static bool _$favoritesOnlyMode(SettingsState v) => v.favoritesOnlyMode;
  static const Field<SettingsState, bool> _f$favoritesOnlyMode = Field(
    'favoritesOnlyMode',
    _$favoritesOnlyMode,
  );
  static bool _$autoZipFolders(SettingsState v) => v.autoZipFolders;
  static const Field<SettingsState, bool> _f$autoZipFolders = Field(
    'autoZipFolders',
    _$autoZipFolders,
  );
  static bool _$incomingRequestSound(SettingsState v) => v.incomingRequestSound;
  static const Field<SettingsState, bool> _f$incomingRequestSound = Field(
    'incomingRequestSound',
    _$incomingRequestSound,
  );
  static bool _$transferCompleteSound(SettingsState v) =>
      v.transferCompleteSound;
  static const Field<SettingsState, bool> _f$transferCompleteSound = Field(
    'transferCompleteSound',
    _$transferCompleteSound,
  );
  static int _$maxConcurrentTransfers(SettingsState v) =>
      v.maxConcurrentTransfers;
  static const Field<SettingsState, int> _f$maxConcurrentTransfers = Field(
    'maxConcurrentTransfers',
    _$maxConcurrentTransfers,
  );
  static bool _$skipChecksumForLargeFiles(SettingsState v) =>
      v.skipChecksumForLargeFiles;
  static const Field<SettingsState, bool> _f$skipChecksumForLargeFiles = Field(
    'skipChecksumForLargeFiles',
    _$skipChecksumForLargeFiles,
  );
  static bool _$forceIpv4(SettingsState v) => v.forceIpv4;
  static const Field<SettingsState, bool> _f$forceIpv4 = Field(
    'forceIpv4',
    _$forceIpv4,
  );
  static int _$maxTransferSpeedMbps(SettingsState v) => v.maxTransferSpeedMbps;
  static const Field<SettingsState, int> _f$maxTransferSpeedMbps = Field(
    'maxTransferSpeedMbps',
    _$maxTransferSpeedMbps,
  );
  static bool _$autoCopyTextFromFavorites(SettingsState v) =>
      v.autoCopyTextFromFavorites;
  static const Field<SettingsState, bool> _f$autoCopyTextFromFavorites = Field(
    'autoCopyTextFromFavorites',
    _$autoCopyTextFromFavorites,
  );
  static bool _$autoOpenUrlsFromFavorites(SettingsState v) =>
      v.autoOpenUrlsFromFavorites;
  static const Field<SettingsState, bool> _f$autoOpenUrlsFromFavorites = Field(
    'autoOpenUrlsFromFavorites',
    _$autoOpenUrlsFromFavorites,
  );
  static String _$duplicateConflictStrategy(SettingsState v) =>
      v.duplicateConflictStrategy;
  static const Field<SettingsState, String> _f$duplicateConflictStrategy =
      Field('duplicateConflictStrategy', _$duplicateConflictStrategy);
  static bool _$enableHaptics(SettingsState v) => v.enableHaptics;
  static const Field<SettingsState, bool> _f$enableHaptics = Field(
    'enableHaptics',
    _$enableHaptics,
  );
  static bool _$notificationPrivacyMode(SettingsState v) =>
      v.notificationPrivacyMode;
  static const Field<SettingsState, bool> _f$notificationPrivacyMode = Field(
    'notificationPrivacyMode',
    _$notificationPrivacyMode,
  );
  static int _$autoStopServerMinutes(SettingsState v) =>
      v.autoStopServerMinutes;
  static const Field<SettingsState, int> _f$autoStopServerMinutes = Field(
    'autoStopServerMinutes',
    _$autoStopServerMinutes,
  );
  static bool _$receiveOnceMode(SettingsState v) => v.receiveOnceMode;
  static const Field<SettingsState, bool> _f$receiveOnceMode = Field(
    'receiveOnceMode',
    _$receiveOnceMode,
  );
  static int _$discoveryTimeout(SettingsState v) => v.discoveryTimeout;
  static const Field<SettingsState, int> _f$discoveryTimeout = Field(
    'discoveryTimeout',
    _$discoveryTimeout,
  );
  static bool _$advancedSettings(SettingsState v) => v.advancedSettings;
  static const Field<SettingsState, bool> _f$advancedSettings = Field(
    'advancedSettings',
    _$advancedSettings,
  );

  @override
  final MappableFields<SettingsState> fields = const {
    #showToken: _f$showToken,
    #alias: _f$alias,
    #theme: _f$theme,
    #colorMode: _f$colorMode,
    #customColor: _f$customColor,
    #locale: _f$locale,
    #port: _f$port,
    #networkWhitelist: _f$networkWhitelist,
    #networkBlacklist: _f$networkBlacklist,
    #multicastGroup: _f$multicastGroup,
    #destination: _f$destination,
    #saveToGallery: _f$saveToGallery,
    #saveToHistory: _f$saveToHistory,
    #quickSave: _f$quickSave,
    #quickSaveFromFavorites: _f$quickSaveFromFavorites,
    #receivePin: _f$receivePin,
    #autoFinish: _f$autoFinish,
    #minimizeToTray: _f$minimizeToTray,
    #https: _f$https,
    #sendMode: _f$sendMode,
    #saveWindowPlacement: _f$saveWindowPlacement,
    #alwaysOnTop: _f$alwaysOnTop,
    #enableAnimations: _f$enableAnimations,
    #deviceType: _f$deviceType,
    #deviceModel: _f$deviceModel,
    #shareViaLinkAutoAccept: _f$shareViaLinkAutoAccept,
    #receiveViaLinkAutoAccept: _f$receiveViaLinkAutoAccept,
    #createChecksums: _f$createChecksums,
    #verifyChecksums: _f$verifyChecksums,
    #sortFilesByType: _f$sortFilesByType,
    #warnBeforeAutoAcceptApk: _f$warnBeforeAutoAcceptApk,
    #defaultStartTab: _f$defaultStartTab,
    #stripExifMetadata: _f$stripExifMetadata,
    #convertModernImagesToJpg: _f$convertModernImagesToJpg,
    #arabicFontFamily: _f$arabicFontFamily,
    #favoritesOnlyMode: _f$favoritesOnlyMode,
    #autoZipFolders: _f$autoZipFolders,
    #incomingRequestSound: _f$incomingRequestSound,
    #transferCompleteSound: _f$transferCompleteSound,
    #maxConcurrentTransfers: _f$maxConcurrentTransfers,
    #skipChecksumForLargeFiles: _f$skipChecksumForLargeFiles,
    #forceIpv4: _f$forceIpv4,
    #maxTransferSpeedMbps: _f$maxTransferSpeedMbps,
    #autoCopyTextFromFavorites: _f$autoCopyTextFromFavorites,
    #autoOpenUrlsFromFavorites: _f$autoOpenUrlsFromFavorites,
    #duplicateConflictStrategy: _f$duplicateConflictStrategy,
    #enableHaptics: _f$enableHaptics,
    #notificationPrivacyMode: _f$notificationPrivacyMode,
    #autoStopServerMinutes: _f$autoStopServerMinutes,
    #receiveOnceMode: _f$receiveOnceMode,
    #discoveryTimeout: _f$discoveryTimeout,
    #advancedSettings: _f$advancedSettings,
  };

  static SettingsState _instantiate(DecodingData data) {
    return SettingsState(
      showToken: data.dec(_f$showToken),
      alias: data.dec(_f$alias),
      theme: data.dec(_f$theme),
      colorMode: data.dec(_f$colorMode),
      customColor: data.dec(_f$customColor),
      locale: data.dec(_f$locale),
      port: data.dec(_f$port),
      networkWhitelist: data.dec(_f$networkWhitelist),
      networkBlacklist: data.dec(_f$networkBlacklist),
      multicastGroup: data.dec(_f$multicastGroup),
      destination: data.dec(_f$destination),
      saveToGallery: data.dec(_f$saveToGallery),
      saveToHistory: data.dec(_f$saveToHistory),
      quickSave: data.dec(_f$quickSave),
      quickSaveFromFavorites: data.dec(_f$quickSaveFromFavorites),
      receivePin: data.dec(_f$receivePin),
      autoFinish: data.dec(_f$autoFinish),
      minimizeToTray: data.dec(_f$minimizeToTray),
      https: data.dec(_f$https),
      sendMode: data.dec(_f$sendMode),
      saveWindowPlacement: data.dec(_f$saveWindowPlacement),
      alwaysOnTop: data.dec(_f$alwaysOnTop),
      enableAnimations: data.dec(_f$enableAnimations),
      deviceType: data.dec(_f$deviceType),
      deviceModel: data.dec(_f$deviceModel),
      shareViaLinkAutoAccept: data.dec(_f$shareViaLinkAutoAccept),
      receiveViaLinkAutoAccept: data.dec(_f$receiveViaLinkAutoAccept),
      createChecksums: data.dec(_f$createChecksums),
      verifyChecksums: data.dec(_f$verifyChecksums),
      sortFilesByType: data.dec(_f$sortFilesByType),
      warnBeforeAutoAcceptApk: data.dec(_f$warnBeforeAutoAcceptApk),
      defaultStartTab: data.dec(_f$defaultStartTab),
      stripExifMetadata: data.dec(_f$stripExifMetadata),
      convertModernImagesToJpg: data.dec(_f$convertModernImagesToJpg),
      arabicFontFamily: data.dec(_f$arabicFontFamily),
      favoritesOnlyMode: data.dec(_f$favoritesOnlyMode),
      autoZipFolders: data.dec(_f$autoZipFolders),
      incomingRequestSound: data.dec(_f$incomingRequestSound),
      transferCompleteSound: data.dec(_f$transferCompleteSound),
      maxConcurrentTransfers: data.dec(_f$maxConcurrentTransfers),
      skipChecksumForLargeFiles: data.dec(_f$skipChecksumForLargeFiles),
      forceIpv4: data.dec(_f$forceIpv4),
      maxTransferSpeedMbps: data.dec(_f$maxTransferSpeedMbps),
      autoCopyTextFromFavorites: data.dec(_f$autoCopyTextFromFavorites),
      autoOpenUrlsFromFavorites: data.dec(_f$autoOpenUrlsFromFavorites),
      duplicateConflictStrategy: data.dec(_f$duplicateConflictStrategy),
      enableHaptics: data.dec(_f$enableHaptics),
      notificationPrivacyMode: data.dec(_f$notificationPrivacyMode),
      autoStopServerMinutes: data.dec(_f$autoStopServerMinutes),
      receiveOnceMode: data.dec(_f$receiveOnceMode),
      discoveryTimeout: data.dec(_f$discoveryTimeout),
      advancedSettings: data.dec(_f$advancedSettings),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static SettingsState fromJson(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<SettingsState>(map);
  }

  static SettingsState deserialize(String json) {
    return ensureInitialized().decodeJson<SettingsState>(json);
  }
}

mixin SettingsStateMappable {
  String serialize() {
    return SettingsStateMapper.ensureInitialized().encodeJson<SettingsState>(
      this as SettingsState,
    );
  }

  Map<String, dynamic> toJson() {
    return SettingsStateMapper.ensureInitialized().encodeMap<SettingsState>(
      this as SettingsState,
    );
  }

  SettingsStateCopyWith<SettingsState, SettingsState, SettingsState>
  get copyWith => _SettingsStateCopyWithImpl<SettingsState, SettingsState>(
    this as SettingsState,
    $identity,
    $identity,
  );
  @override
  String toString() {
    return SettingsStateMapper.ensureInitialized().stringifyValue(
      this as SettingsState,
    );
  }

  @override
  bool operator ==(Object other) {
    return SettingsStateMapper.ensureInitialized().equalsValue(
      this as SettingsState,
      other,
    );
  }

  @override
  int get hashCode {
    return SettingsStateMapper.ensureInitialized().hashValue(
      this as SettingsState,
    );
  }
}

extension SettingsStateValueCopy<$R, $Out>
    on ObjectCopyWith<$R, SettingsState, $Out> {
  SettingsStateCopyWith<$R, SettingsState, $Out> get $asSettingsState =>
      $base.as((v, t, t2) => _SettingsStateCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class SettingsStateCopyWith<$R, $In extends SettingsState, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>?
  get networkWhitelist;
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>?
  get networkBlacklist;
  $R call({
    String? showToken,
    String? alias,
    ThemeMode? theme,
    ColorMode? colorMode,
    Color? customColor,
    AppLocale? locale,
    int? port,
    List<String>? networkWhitelist,
    List<String>? networkBlacklist,
    String? multicastGroup,
    String? destination,
    bool? saveToGallery,
    bool? saveToHistory,
    bool? quickSave,
    bool? quickSaveFromFavorites,
    String? receivePin,
    bool? autoFinish,
    bool? minimizeToTray,
    bool? https,
    SendMode? sendMode,
    bool? saveWindowPlacement,
    bool? alwaysOnTop,
    bool? enableAnimations,
    DeviceType? deviceType,
    String? deviceModel,
    bool? shareViaLinkAutoAccept,
    bool? receiveViaLinkAutoAccept,
    bool? createChecksums,
    bool? verifyChecksums,
    bool? sortFilesByType,
    bool? warnBeforeAutoAcceptApk,
    String? defaultStartTab,
    bool? stripExifMetadata,
    bool? convertModernImagesToJpg,
    String? arabicFontFamily,
    bool? favoritesOnlyMode,
    bool? autoZipFolders,
    bool? incomingRequestSound,
    bool? transferCompleteSound,
    int? maxConcurrentTransfers,
    bool? skipChecksumForLargeFiles,
    bool? forceIpv4,
    int? maxTransferSpeedMbps,
    bool? autoCopyTextFromFavorites,
    bool? autoOpenUrlsFromFavorites,
    String? duplicateConflictStrategy,
    bool? enableHaptics,
    bool? notificationPrivacyMode,
    int? autoStopServerMinutes,
    bool? receiveOnceMode,
    int? discoveryTimeout,
    bool? advancedSettings,
  });
  SettingsStateCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _SettingsStateCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, SettingsState, $Out>
    implements SettingsStateCopyWith<$R, SettingsState, $Out> {
  _SettingsStateCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<SettingsState> $mapper =
      SettingsStateMapper.ensureInitialized();
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>?
  get networkWhitelist => $value.networkWhitelist != null
      ? ListCopyWith(
          $value.networkWhitelist!,
          (v, t) => ObjectCopyWith(v, $identity, t),
          (v) => call(networkWhitelist: v),
        )
      : null;
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>?
  get networkBlacklist => $value.networkBlacklist != null
      ? ListCopyWith(
          $value.networkBlacklist!,
          (v, t) => ObjectCopyWith(v, $identity, t),
          (v) => call(networkBlacklist: v),
        )
      : null;
  @override
  $R call({
    String? showToken,
    String? alias,
    ThemeMode? theme,
    ColorMode? colorMode,
    Color? customColor,
    Object? locale = $none,
    int? port,
    Object? networkWhitelist = $none,
    Object? networkBlacklist = $none,
    String? multicastGroup,
    Object? destination = $none,
    bool? saveToGallery,
    bool? saveToHistory,
    bool? quickSave,
    bool? quickSaveFromFavorites,
    Object? receivePin = $none,
    bool? autoFinish,
    bool? minimizeToTray,
    bool? https,
    SendMode? sendMode,
    bool? saveWindowPlacement,
    bool? alwaysOnTop,
    bool? enableAnimations,
    Object? deviceType = $none,
    Object? deviceModel = $none,
    bool? shareViaLinkAutoAccept,
    bool? receiveViaLinkAutoAccept,
    bool? createChecksums,
    bool? verifyChecksums,
    bool? sortFilesByType,
    bool? warnBeforeAutoAcceptApk,
    String? defaultStartTab,
    bool? stripExifMetadata,
    bool? convertModernImagesToJpg,
    String? arabicFontFamily,
    bool? favoritesOnlyMode,
    bool? autoZipFolders,
    bool? incomingRequestSound,
    bool? transferCompleteSound,
    int? maxConcurrentTransfers,
    bool? skipChecksumForLargeFiles,
    bool? forceIpv4,
    int? maxTransferSpeedMbps,
    bool? autoCopyTextFromFavorites,
    bool? autoOpenUrlsFromFavorites,
    String? duplicateConflictStrategy,
    bool? enableHaptics,
    bool? notificationPrivacyMode,
    int? autoStopServerMinutes,
    bool? receiveOnceMode,
    int? discoveryTimeout,
    bool? advancedSettings,
  }) => $apply(
    FieldCopyWithData({
      if (showToken != null) #showToken: showToken,
      if (alias != null) #alias: alias,
      if (theme != null) #theme: theme,
      if (colorMode != null) #colorMode: colorMode,
      if (customColor != null) #customColor: customColor,
      if (locale != $none) #locale: locale,
      if (port != null) #port: port,
      if (networkWhitelist != $none) #networkWhitelist: networkWhitelist,
      if (networkBlacklist != $none) #networkBlacklist: networkBlacklist,
      if (multicastGroup != null) #multicastGroup: multicastGroup,
      if (destination != $none) #destination: destination,
      if (saveToGallery != null) #saveToGallery: saveToGallery,
      if (saveToHistory != null) #saveToHistory: saveToHistory,
      if (quickSave != null) #quickSave: quickSave,
      if (quickSaveFromFavorites != null)
        #quickSaveFromFavorites: quickSaveFromFavorites,
      if (receivePin != $none) #receivePin: receivePin,
      if (autoFinish != null) #autoFinish: autoFinish,
      if (minimizeToTray != null) #minimizeToTray: minimizeToTray,
      if (https != null) #https: https,
      if (sendMode != null) #sendMode: sendMode,
      if (saveWindowPlacement != null)
        #saveWindowPlacement: saveWindowPlacement,
      if (alwaysOnTop != null) #alwaysOnTop: alwaysOnTop,
      if (enableAnimations != null) #enableAnimations: enableAnimations,
      if (deviceType != $none) #deviceType: deviceType,
      if (deviceModel != $none) #deviceModel: deviceModel,
      if (shareViaLinkAutoAccept != null)
        #shareViaLinkAutoAccept: shareViaLinkAutoAccept,
      if (receiveViaLinkAutoAccept != null)
        #receiveViaLinkAutoAccept: receiveViaLinkAutoAccept,
      if (createChecksums != null) #createChecksums: createChecksums,
      if (verifyChecksums != null) #verifyChecksums: verifyChecksums,
      if (sortFilesByType != null) #sortFilesByType: sortFilesByType,
      if (warnBeforeAutoAcceptApk != null)
        #warnBeforeAutoAcceptApk: warnBeforeAutoAcceptApk,
      if (defaultStartTab != null) #defaultStartTab: defaultStartTab,
      if (stripExifMetadata != null) #stripExifMetadata: stripExifMetadata,
      if (convertModernImagesToJpg != null)
        #convertModernImagesToJpg: convertModernImagesToJpg,
      if (arabicFontFamily != null) #arabicFontFamily: arabicFontFamily,
      if (favoritesOnlyMode != null) #favoritesOnlyMode: favoritesOnlyMode,
      if (autoZipFolders != null) #autoZipFolders: autoZipFolders,
      if (incomingRequestSound != null)
        #incomingRequestSound: incomingRequestSound,
      if (transferCompleteSound != null)
        #transferCompleteSound: transferCompleteSound,
      if (maxConcurrentTransfers != null)
        #maxConcurrentTransfers: maxConcurrentTransfers,
      if (skipChecksumForLargeFiles != null)
        #skipChecksumForLargeFiles: skipChecksumForLargeFiles,
      if (forceIpv4 != null) #forceIpv4: forceIpv4,
      if (maxTransferSpeedMbps != null)
        #maxTransferSpeedMbps: maxTransferSpeedMbps,
      if (autoCopyTextFromFavorites != null)
        #autoCopyTextFromFavorites: autoCopyTextFromFavorites,
      if (autoOpenUrlsFromFavorites != null)
        #autoOpenUrlsFromFavorites: autoOpenUrlsFromFavorites,
      if (duplicateConflictStrategy != null)
        #duplicateConflictStrategy: duplicateConflictStrategy,
      if (enableHaptics != null) #enableHaptics: enableHaptics,
      if (notificationPrivacyMode != null)
        #notificationPrivacyMode: notificationPrivacyMode,
      if (autoStopServerMinutes != null)
        #autoStopServerMinutes: autoStopServerMinutes,
      if (receiveOnceMode != null) #receiveOnceMode: receiveOnceMode,
      if (discoveryTimeout != null) #discoveryTimeout: discoveryTimeout,
      if (advancedSettings != null) #advancedSettings: advancedSettings,
    }),
  );
  @override
  SettingsState $make(CopyWithData data) => SettingsState(
    showToken: data.get(#showToken, or: $value.showToken),
    alias: data.get(#alias, or: $value.alias),
    theme: data.get(#theme, or: $value.theme),
    colorMode: data.get(#colorMode, or: $value.colorMode),
    customColor: data.get(#customColor, or: $value.customColor),
    locale: data.get(#locale, or: $value.locale),
    port: data.get(#port, or: $value.port),
    networkWhitelist: data.get(#networkWhitelist, or: $value.networkWhitelist),
    networkBlacklist: data.get(#networkBlacklist, or: $value.networkBlacklist),
    multicastGroup: data.get(#multicastGroup, or: $value.multicastGroup),
    destination: data.get(#destination, or: $value.destination),
    saveToGallery: data.get(#saveToGallery, or: $value.saveToGallery),
    saveToHistory: data.get(#saveToHistory, or: $value.saveToHistory),
    quickSave: data.get(#quickSave, or: $value.quickSave),
    quickSaveFromFavorites: data.get(
      #quickSaveFromFavorites,
      or: $value.quickSaveFromFavorites,
    ),
    receivePin: data.get(#receivePin, or: $value.receivePin),
    autoFinish: data.get(#autoFinish, or: $value.autoFinish),
    minimizeToTray: data.get(#minimizeToTray, or: $value.minimizeToTray),
    https: data.get(#https, or: $value.https),
    sendMode: data.get(#sendMode, or: $value.sendMode),
    saveWindowPlacement: data.get(
      #saveWindowPlacement,
      or: $value.saveWindowPlacement,
    ),
    alwaysOnTop: data.get(#alwaysOnTop, or: $value.alwaysOnTop),
    enableAnimations: data.get(#enableAnimations, or: $value.enableAnimations),
    deviceType: data.get(#deviceType, or: $value.deviceType),
    deviceModel: data.get(#deviceModel, or: $value.deviceModel),
    shareViaLinkAutoAccept: data.get(
      #shareViaLinkAutoAccept,
      or: $value.shareViaLinkAutoAccept,
    ),
    receiveViaLinkAutoAccept: data.get(
      #receiveViaLinkAutoAccept,
      or: $value.receiveViaLinkAutoAccept,
    ),
    createChecksums: data.get(#createChecksums, or: $value.createChecksums),
    verifyChecksums: data.get(#verifyChecksums, or: $value.verifyChecksums),
    sortFilesByType: data.get(#sortFilesByType, or: $value.sortFilesByType),
    warnBeforeAutoAcceptApk: data.get(
      #warnBeforeAutoAcceptApk,
      or: $value.warnBeforeAutoAcceptApk,
    ),
    defaultStartTab: data.get(#defaultStartTab, or: $value.defaultStartTab),
    stripExifMetadata: data.get(
      #stripExifMetadata,
      or: $value.stripExifMetadata,
    ),
    convertModernImagesToJpg: data.get(
      #convertModernImagesToJpg,
      or: $value.convertModernImagesToJpg,
    ),
    arabicFontFamily: data.get(#arabicFontFamily, or: $value.arabicFontFamily),
    favoritesOnlyMode: data.get(
      #favoritesOnlyMode,
      or: $value.favoritesOnlyMode,
    ),
    autoZipFolders: data.get(#autoZipFolders, or: $value.autoZipFolders),
    incomingRequestSound: data.get(
      #incomingRequestSound,
      or: $value.incomingRequestSound,
    ),
    transferCompleteSound: data.get(
      #transferCompleteSound,
      or: $value.transferCompleteSound,
    ),
    maxConcurrentTransfers: data.get(
      #maxConcurrentTransfers,
      or: $value.maxConcurrentTransfers,
    ),
    skipChecksumForLargeFiles: data.get(
      #skipChecksumForLargeFiles,
      or: $value.skipChecksumForLargeFiles,
    ),
    forceIpv4: data.get(#forceIpv4, or: $value.forceIpv4),
    maxTransferSpeedMbps: data.get(
      #maxTransferSpeedMbps,
      or: $value.maxTransferSpeedMbps,
    ),
    autoCopyTextFromFavorites: data.get(
      #autoCopyTextFromFavorites,
      or: $value.autoCopyTextFromFavorites,
    ),
    autoOpenUrlsFromFavorites: data.get(
      #autoOpenUrlsFromFavorites,
      or: $value.autoOpenUrlsFromFavorites,
    ),
    duplicateConflictStrategy: data.get(
      #duplicateConflictStrategy,
      or: $value.duplicateConflictStrategy,
    ),
    enableHaptics: data.get(#enableHaptics, or: $value.enableHaptics),
    notificationPrivacyMode: data.get(
      #notificationPrivacyMode,
      or: $value.notificationPrivacyMode,
    ),
    autoStopServerMinutes: data.get(
      #autoStopServerMinutes,
      or: $value.autoStopServerMinutes,
    ),
    receiveOnceMode: data.get(#receiveOnceMode, or: $value.receiveOnceMode),
    discoveryTimeout: data.get(#discoveryTimeout, or: $value.discoveryTimeout),
    advancedSettings: data.get(#advancedSettings, or: $value.advancedSettings),
  );

  @override
  SettingsStateCopyWith<$R2, SettingsState, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _SettingsStateCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

