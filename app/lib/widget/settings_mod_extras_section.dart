import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/receive_history_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/auto_backup_helper.dart';
import 'package:localsend_app/util/auto_extract_zip_helper.dart';
import 'package:localsend_app/util/bandwidth_tracker_helper.dart';
import 'package:localsend_app/util/cache_cleaner_helper.dart';
import 'package:localsend_app/util/conflict_suffix_helper.dart';
import 'package:localsend_app/util/debug_log_export_helper.dart';
import 'package:localsend_app/util/duplicate_detection_helper.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/android_mod_channel.dart';
import 'package:localsend_app/util/native/directories.dart';
import 'package:localsend_app/util/network_troubleshooter_helper.dart';
import 'package:localsend_app/util/transfer_report_helper.dart';
import 'package:localsend_app/util/update_checker_helper.dart';
import 'package:localsend_app/util/usb_tethering_helper.dart';
import 'package:localsend_app/util/windows_firewall_helper.dart';
import 'package:localsend_app/widget/arabic_font_preview_card.dart';
import 'package:localsend_app/widget/dialogs/activity_center_dialog.dart';
import 'package:localsend_app/widget/dialogs/device_groups_dialog.dart';
import 'package:localsend_app/widget/dialogs/duplicate_scanner_dialog.dart';
import 'package:localsend_app/widget/dialogs/encrypted_qr_dialog.dart';
import 'package:localsend_app/widget/dialogs/group_chat_rooms_dialog.dart';
import 'package:localsend_app/widget/dialogs/offline_faq_dialog.dart';
import 'package:localsend_app/widget/dialogs/session_inspector_dialog.dart';
import 'package:localsend_app/widget/dialogs/shortcuts_cheat_sheet_dialog.dart';
import 'package:localsend_app/widget/dialogs/storage_breakdown_dialog.dart';
import 'package:localsend_app/widget/dialogs/transfer_dashboard_dialog.dart';
import 'package:localsend_app/widget/dialogs/vesec_update_progress_dialog.dart';
import 'package:localsend_app/widget/mesh_topology_view.dart';
import 'package:localsend_app/widget/settings_guide_card.dart';
import 'package:localsend_app/widget/theme_accent_carousel.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Modular settings section for VeSec Phases 5, 6, and 7.
class SettingsModExtrasSection extends StatefulWidget {
  const SettingsModExtrasSection({super.key});

  @override
  State<SettingsModExtrasSection> createState() => _SettingsModExtrasSectionState();
}

class _SettingsModExtrasSectionState extends State<SettingsModExtrasSection> with Refena {
  bool _checkingUpdates = false;
  bool _runningDryRun = false;
  int? _cacheBytes;

  Future<void> _runUpdateDryRun() async {
    setState(() => _runningDryRun = true);
    final result = await UpdateCheckerHelper.checkLatest();
    if (!mounted) return;
    setState(() => _runningDryRun = false);

    final sizeBytes = result.assetSizeBytes;
    final sizeText = (sizeBytes != null && sizeBytes > 0)
        ? '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB ($sizeBytes bytes)'
        : '-';
    final tagText = (result.tagName != null && result.tagName!.isNotEmpty) ? result.tagName! : '-';
    final latestText = '${result.displayVersionLabel} ($tagText)';
    final assetText = (result.assetFileName != null && result.assetFileName!.isNotEmpty) ? result.assetFileName! : '-';
    final urlText = (result.assetDownloadUrl != null && result.assetDownloadUrl!.isNotEmpty) ? result.assetDownloadUrl! : result.releaseUrl;
    final wouldUpdateText = result.status == UpdateCheckStatus.updateAvailable && result.hasUpdate
        ? ModStrings.updateDryRunWouldUpdate
        : (result.status == UpdateCheckStatus.upToDate ? ModStrings.updateDryRunNoUpdate : result.status.name);

    final copySummary = [
      'Status: ${result.status.name}',
      'Would update: ${result.hasUpdate}',
      'Current: ${result.currentVersion}',
      'Latest: $latestText',
      'Asset: $assetText',
      'Size: $sizeText',
      'URL: $urlText',
    ].join('\n');

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.bug_report_outlined, size: 20, color: Color(0xFF00E5FF)),
            const SizedBox(width: 8),
            Expanded(child: Text(ModStrings.updateDryRunDialogTitle)),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _dryRunRow(dialogCtx, 'الإصدار الحالي', result.currentVersion),
                _dryRunRow(dialogCtx, 'أحدث إصدار', latestText),
                _dryRunRow(dialogCtx, 'الملف المطابق', assetText, ltr: true),
                _dryRunRow(dialogCtx, 'حجم الملف', sizeText, ltr: true),
                _dryRunRow(dialogCtx, 'هل سيُفعّل التحديث؟', wouldUpdateText),
                const SizedBox(height: 8),
                Text('browser_download_url', style: Theme.of(dialogCtx).textTheme.labelSmall?.copyWith(color: Colors.grey)),
                const SizedBox(height: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(dialogCtx).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      urlText,
                      style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  ModStrings.updateDryRunNoDownloadNote,
                  style: Theme.of(dialogCtx).textTheme.bodySmall?.copyWith(color: const Color(0xFF00E5FF)),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: copySummary));
              if (dialogCtx.mounted) {
                ScaffoldMessenger.of(dialogCtx).showSnackBar(SnackBar(content: Text(ModStrings.updateDryRunCopied)));
              }
            },
            icon: const Icon(Icons.copy, size: 16),
            label: Text(ModStrings.copyMessage),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(ModStrings.dismiss),
          ),
        ],
      ),
    );
  }

  Widget _dryRunRow(BuildContext context, String label, String value, {bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.grey)),
          const SizedBox(height: 1),
          Directionality(
            textDirection: ltr ? TextDirection.ltr : Directionality.of(context),
            child: SelectableText(value, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    // ignore: discarded_futures
    _refreshCacheSize();
  }

  Future<void> _refreshCacheSize() async {
    final bytes = await CacheCleanerHelper.calculateTempCacheBytes();
    if (mounted) setState(() => _cacheBytes = bytes);
  }

  Future<void> _checkUpdates() async {
    setState(() => _checkingUpdates = true);
    final result = await UpdateCheckerHelper.checkLatest();
    if (!mounted) return;
    setState(() => _checkingUpdates = false);

    switch (result.status) {
      case UpdateCheckStatus.updateAvailable:
        break;
      case UpdateCheckStatus.upToDate:
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${ModStrings.upToDate} (${result.currentVersion})')));
        return;
      case UpdateCheckStatus.noReleasePublished:
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.noPublishedRelease)));
        return;
      case UpdateCheckStatus.rateLimited:
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.updateRateLimited)));
        return;
      case UpdateCheckStatus.invalidResponse:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.statusCode != null ? '${ModStrings.updateInvalidResponse} (${result.statusCode})' : ModStrings.updateInvalidResponse,
            ),
          ),
        );
        return;
      case UpdateCheckStatus.networkError:
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.updateCheckFailed)));
        return;
    }

    final versionLabel = result.displayVersionLabel;

    await showDialog<void>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(ModStrings.updateAvailable(versionLabel)),
        content: Directionality(
          textDirection: TextDirection.ltr,
          child: Text('${result.currentVersion} → $versionLabel'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dCtx).pop(), child: Text(ModStrings.keepGoing)),
          FilledButton.icon(
            onPressed: () async {
              Navigator.of(dCtx).pop();
              await VesecUpdateProgressDialog.start(context, result);
            },
            icon: const Icon(Icons.download_outlined, size: 18),
            label: Text(ModStrings.updateNow),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final persistence = ref.read(persistenceProvider);
    final favorites = context.watch(favoritesProvider);
    final syncDeviceId = persistence.getClipboardSyncDeviceId();
    final quietEnabled = persistence.isQuietHoursEnabled();
    final sharedEnabled = persistence.isSharedFolderEnabled();
    final sharedPath = persistence.getSharedFolderPath();
    final compression = persistence.getImageCompressionPreset();
    final blurThumbs = persistence.isBlurIncomingThumbnails();
    final autoBackup = persistence.isAutoBackupEnabled();

    final extrasExpanded = persistence.isSettingsSectionExpanded('mod_extras', defaultValue: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SettingsGuideCard(),
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () async {
                  await persistence.setSettingsSectionExpanded('mod_extras', !extrasExpanded);
                  if (mounted) setState(() {});
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ModStrings.modExtrasSectionTitle,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ModStrings.modExtrasSectionSub,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      AnimatedRotation(
                        turns: extrasExpanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(Icons.keyboard_arrow_down, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: extrasExpanded
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Phase 5: Live Clipboard Sync (single trusted device)
                            ListTile(
                              leading: const Icon(Icons.sync),
                              title: Text(ModStrings.liveClipboardSync),
                              subtitle: Text(ModStrings.liveClipboardSyncDesc),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: favorites.any((f) => f.fingerprint == syncDeviceId) ? syncDeviceId : '',
                                  underline: const SizedBox.shrink(),
                                  items: [
                                    DropdownMenuItem(
                                      value: '',
                                      child: Text(ModStrings.syncOff, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    ...favorites.map(
                                      (f) => DropdownMenuItem(
                                        value: f.fingerprint,
                                        child: Text(f.alias, overflow: TextOverflow.ellipsis),
                                      ),
                                    ),
                                  ],
                                  onChanged: (val) async {
                                    await persistence.setClipboardSyncDeviceId(val == null || val.isEmpty ? null : val);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 5: Check for Updates
                            ListTile(
                              leading: const Icon(Icons.system_update_outlined),
                              title: Text(ModStrings.checkForUpdates),
                              subtitle: Text(ModStrings.subCheckForUpdates),
                              trailing: _checkingUpdates
                                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.chevron_right),
                              onTap: _checkingUpdates ? null : _checkUpdates,
                            ),
                            ListTile(
                              leading: const Icon(Icons.bug_report_outlined, color: Color(0xFF00E5FF)),
                              title: Text(ModStrings.updateDryRunTitle),
                              subtitle: Text(ModStrings.updateDryRunSub),
                              trailing: _runningDryRun
                                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.chevron_right),
                              onTap: _runningDryRun ? null : _runUpdateDryRun,
                            ),
                            if (Platform.isWindows)
                              ListTile(
                                leading: const Icon(Icons.terminal_rounded),
                                title: Text(ModStrings.updateViaPowerShellAdmin),
                                subtitle: Text(ModStrings.updateViaPowerShellAdminSub),
                                trailing: const Icon(Icons.open_in_new, size: 18),
                                onTap: () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  final exeDir = File(Platform.resolvedExecutable).parent.path;
                                  final installDir = exeDir.isNotEmpty ? exeDir : r'C:\Program Files\vesec-rolling-main-windows-x64';
                                  final cmd =
                                      'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$installDir\\vesec-updater.ps1" -InstallDir "$installDir"';
                                  await Clipboard.setData(ClipboardData(text: cmd));
                                  final escapedCmd = cmd.replaceAll("'", "''");
                                  final launcher = "Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoExit','-Command','$escapedCmd'";
                                  try {
                                    await Process.start(
                                      'powershell.exe',
                                      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', launcher],
                                      mode: ProcessStartMode.detached,
                                    );
                                    if (mounted) {
                                      messenger.showSnackBar(
                                        SnackBar(content: Text(ModStrings.updateViaPowerShellCopied)),
                                      );
                                    }
                                  } catch (_) {
                                    if (mounted) {
                                      messenger.showSnackBar(
                                        SnackBar(content: Text(ModStrings.updateViaPowerShellFailed)),
                                      );
                                    }
                                  }
                                },
                              ),
                            const Divider(height: 1),
                            // Phase 6: Scheduled Quiet Hours
                            SwitchListTile(
                              secondary: const Icon(Icons.bedtime_outlined),
                              title: Text(ModStrings.quietHours),
                              subtitle: Text(ModStrings.quietHoursRange(persistence.getQuietHoursStart(), persistence.getQuietHoursEnd())),
                              value: quietEnabled,
                              onChanged: (val) async {
                                await persistence.setQuietHoursEnabled(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 6: Shared Folder Opt-in
                            SwitchListTile(
                              secondary: const Icon(Icons.folder_shared_outlined),
                              title: Text(ModStrings.sharedFolderOptIn),
                              subtitle: sharedPath != null
                                  ? Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Text(sharedPath, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    )
                                  : Text(ModStrings.sharedFolderDesc, maxLines: 1, overflow: TextOverflow.ellipsis),
                              value: sharedEnabled,
                              onChanged: (val) async {
                                if (val && sharedPath == null) {
                                  final picked = await FilePicker.getDirectoryPath();
                                  if (picked == null) return;
                                  await persistence.setSharedFolderPath(picked);
                                }
                                await persistence.setSharedFolderEnabled(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            const Divider(height: 1),
                            // Phase 7: Image Compression Preset
                            ListTile(
                              leading: const Icon(Icons.compress),
                              title: Text(ModStrings.imageCompression),
                              subtitle: Text(ModStrings.subImageCompression),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: compression,
                                  underline: const SizedBox.shrink(),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'original',
                                      child: Text(ModStrings.compressionOriginal, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'high',
                                      child: Text(ModStrings.compressionHigh, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'compact',
                                      child: Text(ModStrings.compressionCompact, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                  ],
                                  onChanged: (val) async {
                                    if (val == null) return;
                                    await persistence.setImageCompressionPreset(val);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 7: Blur Incoming Thumbnails
                            SwitchListTile(
                              secondary: const Icon(Icons.blur_on),
                              title: Text(ModStrings.blurIncomingThumbnails),
                              subtitle: Text(ModStrings.subBlurThumbnails),
                              value: blurThumbs,
                              onChanged: (val) async {
                                await persistence.setBlurIncomingThumbnails(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 7: Device Groups
                            ListTile(
                              leading: const Icon(Icons.group_outlined),
                              title: Text(ModStrings.deviceGroups),
                              subtitle: Text(ModStrings.subDeviceGroups),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                await DeviceGroupsDialog.open(context, persistence: persistence, favorites: favorites);
                              },
                            ),
                            // Phase 7: One-Tap Cache Cleaner
                            ListTile(
                              leading: const Icon(Icons.cleaning_services_outlined),
                              title: Text(ModStrings.cacheCleaner),
                              subtitle: Text(ModStrings.cacheSizeLabel((_cacheBytes ?? 0).asReadableFileSize)),
                              trailing: TextButton(
                                onPressed: () async {
                                  final freed = await CacheCleanerHelper.clearTempCache();
                                  await _refreshCacheSize();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(ModStrings.cacheCleaned(freed.asReadableFileSize))),
                                    );
                                  }
                                },
                                child: Text(ModStrings.cleanCache),
                              ),
                            ),
                            // Phase 7: Daily Auto-Backup of History & Chat
                            SwitchListTile(
                              secondary: const Icon(Icons.backup_outlined),
                              title: Text(ModStrings.autoBackupDaily),
                              subtitle: Text(ModStrings.autoBackupDesc),
                              value: autoBackup,
                              onChanged: (val) async {
                                await persistence.setAutoBackupEnabled(val);
                                if (val) {
                                  final saved = await AutoBackupHelper.backupNow(persistence);
                                  if (saved != null && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.backupSaved(saved))));
                                  }
                                }
                                if (mounted) setState(() {});
                              },
                            ),
                            const Divider(height: 1),
                            // Phase 8: Incognito Alias Mode
                            SwitchListTile(
                              secondary: const Icon(Icons.visibility_off_outlined),
                              title: Text(ModStrings.incognitoMode),
                              subtitle: Text(ModStrings.incognitoModeDesc),
                              value: persistence.isIncognitoAliasMode(),
                              onChanged: (val) async {
                                await persistence.setIncognitoAliasMode(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 8: Preserve File Timestamps
                            SwitchListTile(
                              secondary: const Icon(Icons.history_toggle_off),
                              title: Text(ModStrings.preserveTimestamps),
                              subtitle: Text(ModStrings.subPreserveTimestamps),
                              value: persistence.isPreserveFileTimestamps(),
                              onChanged: (val) async {
                                await persistence.setPreserveFileTimestamps(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 8: Auto-Start on Boot
                            SwitchListTile(
                              secondary: const Icon(Icons.power_settings_new),
                              title: Text(ModStrings.autoStartOnBoot),
                              subtitle: Text(ModStrings.subAutoStartOnBoot),
                              value: persistence.isAutoStartOnBoot(),
                              onChanged: (val) async {
                                await persistence.setAutoStartOnBoot(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 9: Auto-Extract Incoming ZIP
                            SwitchListTile(
                              secondary: const Icon(Icons.folder_zip_outlined),
                              title: Text(ModStrings.autoExtractZip),
                              subtitle: Text(ModStrings.subAutoExtractZip),
                              value: persistence.isAutoExtractIncomingZip(),
                              onChanged: (val) async {
                                await persistence.setAutoExtractIncomingZip(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            if (persistence.isAutoExtractIncomingZip())
                              SwitchListTile(
                                secondary: const Icon(Icons.delete_sweep_outlined),
                                title: Text(ModStrings.deleteZipAfterExtract),
                                subtitle: Text(ModStrings.subDeleteZipAfterExtract),
                                value: persistence.isDeleteZipAfterExtract(),
                                onChanged: (val) async {
                                  await persistence.setDeleteZipAfterExtract(val);
                                  if (mounted) setState(() {});
                                },
                              ),
                            // Phase 9: Default Startup Tab
                            ListTile(
                              leading: const Icon(Icons.tab_outlined),
                              title: Text(ModStrings.startupTabLabel),
                              subtitle: Text(ModStrings.subStartupTab),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: persistence.getDefaultStartupTab(),
                                  underline: const SizedBox.shrink(),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'receive',
                                      child: Text(ModStrings.tabReceive, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'send',
                                      child: Text(ModStrings.tabSend, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'chat',
                                      child: Text(ModStrings.tabChat, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'lastUsed',
                                      child: Text(ModStrings.tabLastUsed, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                  ],
                                  onChanged: (val) async {
                                    if (val == null) return;
                                    await persistence.setDefaultStartupTab(val);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 9: App Lock (PIN)
                            SwitchListTile(
                              secondary: const Icon(Icons.lock_outline),
                              title: Text(ModStrings.appLock),
                              subtitle: Text(ModStrings.appLockDesc),
                              value: persistence.isAppLockEnabled(),
                              onChanged: (val) async {
                                await persistence.setAppLockEnabled(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            const Divider(height: 1),
                            // Phase 10: Watch Folder (Auto-Send)
                            SwitchListTile(
                              secondary: const Icon(Icons.drive_folder_upload_outlined),
                              title: Text(ModStrings.watchFolder),
                              subtitle: persistence.getWatchFolderPath() != null
                                  ? Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Text(persistence.getWatchFolderPath()!, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    )
                                  : Text(ModStrings.watchFolderDesc, maxLines: 1, overflow: TextOverflow.ellipsis),
                              value: persistence.isWatchFolderEnabled(),
                              onChanged: (val) async {
                                if (val && persistence.getWatchFolderPath() == null) {
                                  final picked = await FilePicker.getDirectoryPath();
                                  if (picked == null) return;
                                  await persistence.setWatchFolderPath(picked);
                                }
                                await persistence.setWatchFolderEnabled(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 10: Safe SSID Guard
                            SwitchListTile(
                              secondary: const Icon(Icons.wifi_lock_outlined),
                              title: Text(ModStrings.safeSsidGuard),
                              subtitle: Text(ModStrings.safeSsidGuardDesc),
                              value: persistence.isSafeSsidGuardEnabled(),
                              onChanged: (val) async {
                                await persistence.setSafeSsidGuardEnabled(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 10: Read-Only Safe Mode
                            SwitchListTile(
                              secondary: const Icon(Icons.shield_outlined),
                              title: Text(ModStrings.readOnlySafeMode),
                              subtitle: Text(ModStrings.readOnlySafeModeDesc),
                              value: persistence.isReadOnlySafeMode(),
                              onChanged: (val) async {
                                await persistence.setReadOnlySafeMode(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            const Divider(height: 1),
                            // Phase 11: Session Inspector
                            ListTile(
                              leading: const Icon(Icons.monitor_heart_outlined),
                              title: Text(ModStrings.sessionInspector),
                              subtitle: Text(ModStrings.subSessionInspector),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async => SessionInspectorDialog.open(context),
                            ),
                            // Phase 11: Export PDF Transfer Report
                            ListTile(
                              leading: const Icon(Icons.picture_as_pdf_outlined),
                              title: Text(ModStrings.exportPdfReport),
                              subtitle: Text(ModStrings.subExportPdfReport),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final history = ref.read(receiveHistoryProvider);
                                final saved = await TransferReportHelper.exportPdfReport(history);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.reportExported(saved))));
                                }
                              },
                            ),
                            // Phase 12: One-Tap Network Troubleshooter
                            ListTile(
                              leading: const Icon(Icons.troubleshoot),
                              title: Text(ModStrings.checkConnection),
                              subtitle: Text(ModStrings.subCheckConnection),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final settings = ref.read(settingsProvider);
                                final items = await NetworkTroubleshooterHelper.runChecks(
                                  port: settings.port,
                                  destinationPath: settings.destination,
                                );
                                if (!context.mounted) return;
                                await showDialog<void>(
                                  context: context,
                                  builder: (dCtx) => AlertDialog(
                                    title: Text(ModStrings.networkTroubleshooter),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: items
                                          .map(
                                            (it) => ListTile(
                                              dense: true,
                                              contentPadding: EdgeInsets.zero,
                                              leading: Icon(
                                                it.passed ? Icons.check_circle : Icons.error_outline,
                                                color: it.passed ? Colors.green : Colors.orange,
                                              ),
                                              title: Text(it.label),
                                              subtitle: Text(it.detail),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                    actions: [TextButton(onPressed: () => Navigator.of(dCtx).pop(), child: Text(ModStrings.keepGoing))],
                                  ),
                                );
                              },
                            ),
                            // Phase 12: Lightweight Performance Strip
                            SwitchListTile(
                              secondary: const Icon(Icons.speed),
                              title: Text(ModStrings.performanceStrip),
                              subtitle: Text(ModStrings.subPerfStrip),
                              value: persistence.isShowPerfStrip(),
                              onChanged: (val) async {
                                await persistence.setShowPerfStrip(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 12: Mute Video by Default
                            SwitchListTile(
                              secondary: const Icon(Icons.volume_off_outlined),
                              title: Text(ModStrings.muteVideoDefault),
                              subtitle: Text(ModStrings.subMuteVideoDefault),
                              value: persistence.isMuteVideoByDefault(),
                              onChanged: (val) async {
                                await persistence.setMuteVideoByDefault(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 13: Quiet Small Files
                            SwitchListTile(
                              secondary: const Icon(Icons.notifications_paused_outlined),
                              title: Text(ModStrings.quietSmallFiles),
                              subtitle: Text(ModStrings.subQuietSmallFiles),
                              value: persistence.isQuietSmallFilesEnabled(),
                              onChanged: (val) async {
                                await persistence.setQuietSmallFilesEnabled(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 13: Auto-Pause on Phone Call (Android)
                            SwitchListTile(
                              secondary: const Icon(Icons.phone_paused_outlined),
                              title: Text(ModStrings.autoPauseOnCall),
                              subtitle: Text(ModStrings.subAutoPauseOnCall),
                              value: persistence.isAutoPauseOnCall(),
                              onChanged: (val) async {
                                await persistence.setAutoPauseOnCall(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 13: Strict Original Filename Preservation
                            SwitchListTile(
                              secondary: const Icon(Icons.text_fields),
                              title: Text(ModStrings.strictOriginalFilename),
                              subtitle: Text(ModStrings.subStrictFilename),
                              value: persistence.isStrictOriginalFilename(),
                              onChanged: (val) async {
                                await persistence.setStrictOriginalFilename(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            const Divider(height: 1),
                            // Phase 14: Quick Snooze (Mute 1 Hour)
                            SwitchListTile(
                              secondary: const Icon(Icons.nights_stay_outlined),
                              title: Text(ModStrings.snoozeOneHour),
                              subtitle: persistence.isCurrentlySnoozed()
                                  ? Text(ModStrings.snoozeActive, style: const TextStyle(color: Colors.amber))
                                  : null,
                              value: persistence.isCurrentlySnoozed(),
                              onChanged: (val) async {
                                final until = val ? DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch : 0;
                                await persistence.setSnoozeUntilMs(until);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 14: Wi-Fi Allowlist for Large Transfers
                            ListTile(
                              leading: const Icon(Icons.wifi_protected_setup),
                              title: Text(ModStrings.wifiAllowlistTitle),
                              subtitle: Text(ModStrings.wifiAllowlistLimit(persistence.getLargeTransferLimitMb())),
                            ),
                            const Divider(height: 1),
                            // Phase 15: Quick Profiles (Home, University, Work)
                            ListTile(
                              leading: const Icon(Icons.switch_account_outlined),
                              title: Text(ModStrings.activeProfile),
                              subtitle: Text(ModStrings.subActiveProfile),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: persistence.getActiveProfile(),
                                  underline: const SizedBox.shrink(),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'home',
                                      child: Text(ModStrings.profileHome, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'university',
                                      child: Text(ModStrings.profileUniversity, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'work',
                                      child: Text(ModStrings.profileWork, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                  ],
                                  onChanged: (val) async {
                                    if (val == null) return;
                                    await persistence.setActiveProfile(val);
                                    if (val == 'university' || val == 'work') {
                                      await persistence.setIncognitoAliasMode(true);
                                    } else {
                                      await persistence.setIncognitoAliasMode(false);
                                    }
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 15: Folder Quota Guard
                            ListTile(
                              leading: const Icon(Icons.data_usage),
                              title: Text(ModStrings.folderQuotaGuard),
                              subtitle: Text(ModStrings.subFolderQuota),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<int>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: const [0, 5, 10, 20, 50].contains(persistence.getFolderQuotaGb()) ? persistence.getFolderQuotaGb() : 0,
                                  underline: const SizedBox.shrink(),
                                  items: [0, 5, 10, 20, 50]
                                      .map(
                                        (gb) => DropdownMenuItem(
                                          value: gb,
                                          child: Text(ModStrings.quotaValueLabel(gb), maxLines: 1, overflow: TextOverflow.ellipsis),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) async {
                                    if (val == null) return;
                                    await persistence.setFolderQuotaGb(val);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 15: Auto-Split Large Files
                            SwitchListTile(
                              secondary: const Icon(Icons.call_split),
                              title: Text(ModStrings.autoSplitLargeFiles),
                              subtitle: Text(ModStrings.subAutoSplit),
                              value: persistence.isAutoSplitLargeFiles(),
                              onChanged: (val) async {
                                await persistence.setAutoSplitLargeFiles(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 16: AMOLED Anti-Burn-In Shift
                            SwitchListTile(
                              secondary: const Icon(Icons.display_settings_outlined),
                              title: Text(ModStrings.amoledAntiBurnIn),
                              subtitle: Text(ModStrings.subAmoledAntiBurnIn),
                              value: persistence.isAmoledAntiBurnIn(),
                              onChanged: (val) async {
                                await persistence.setAmoledAntiBurnIn(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 16: Export Debug Logs (.log)
                            ListTile(
                              leading: const Icon(Icons.bug_report_outlined),
                              title: Text(ModStrings.exportDebugLogs),
                              subtitle: Text(ModStrings.subExportDebugLogs),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final saved = await DebugLogExportHelper.exportLogs(persistence);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.logsExported(saved))));
                                }
                              },
                            ),
                            // Phase 17: Anti-Spam Cooldown
                            SwitchListTile(
                              secondary: const Icon(Icons.block),
                              title: Text(ModStrings.antiSpamCooldown),
                              subtitle: Text(ModStrings.subAntiSpam),
                              value: persistence.isAntiSpamCooldownEnabled(),
                              onChanged: (val) async {
                                await persistence.setAntiSpamCooldownEnabled(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 17: Respect .gitignore on Folder Send
                            SwitchListTile(
                              secondary: const Icon(Icons.filter_alt_outlined),
                              title: Text(ModStrings.respectGitignore),
                              subtitle: Text(ModStrings.subRespectGitignore),
                              value: persistence.isRespectGitignore(),
                              onChanged: (val) async {
                                await persistence.setRespectGitignore(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 17: USB Tethering Fast-Path Check
                            ListTile(
                              leading: const Icon(Icons.usb),
                              title: Text(ModStrings.usbTetheringFastPath),
                              subtitle: Text(ModStrings.subUsbTethering),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final found = await UsbTetheringHelper.detectFastInterfaces();
                                if (!context.mounted) return;
                                final msg = found.isEmpty
                                    ? ModStrings.usbInterfaceNotDetected
                                    : '${ModStrings.usbInterfaceDetected}: ${found.join(', ')}';
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                              },
                            ),
                            const Divider(height: 1),
                            // Phase 18: Move Instead of Copy
                            SwitchListTile(
                              secondary: const Icon(Icons.drive_file_move_outlined),
                              title: Text(ModStrings.moveInsteadOfCopy),
                              subtitle: Text(ModStrings.moveInsteadOfCopyDesc),
                              value: persistence.isMoveInsteadOfCopy(),
                              onChanged: (val) async {
                                await persistence.setMoveInsteadOfCopy(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 18: Skip Empty Folders
                            SwitchListTile(
                              secondary: const Icon(Icons.folder_off_outlined),
                              title: Text(ModStrings.skipEmptyFolders),
                              subtitle: Text(ModStrings.subSkipEmptyFolders),
                              value: persistence.isSkipEmptyFolders(),
                              onChanged: (val) async {
                                await persistence.setSkipEmptyFolders(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 18: Auto-Sleep Screen After Transfer
                            SwitchListTile(
                              secondary: const Icon(Icons.screen_lock_portrait_outlined),
                              title: Text(ModStrings.autoSleepAfterTransfer),
                              subtitle: Text(ModStrings.subAutoSleep),
                              value: persistence.isAutoSleepAfterTransfer(),
                              onChanged: (val) async {
                                await persistence.setAutoSleepAfterTransfer(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 18: Reset to Defaults (with Auto-Backup)
                            ListTile(
                              leading: const Icon(Icons.restore, color: Colors.orange),
                              title: Text(ModStrings.resetWithBackup),
                              subtitle: Text(ModStrings.subResetWithBackup),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (dCtx) => AlertDialog(
                                    title: Text(ModStrings.resetWithBackupTitle),
                                    content: Text(ModStrings.resetWithBackupBody),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.of(dCtx).pop(false), child: Text(ModStrings.keepGoing)),
                                      FilledButton(onPressed: () => Navigator.of(dCtx).pop(true), child: Text(ModStrings.resetDefault)),
                                    ],
                                  ),
                                );
                                if (ok == true) {
                                  await AutoBackupHelper.backupNow(persistence);
                                  await persistence.resetUiPreferencesToDefaults();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.resetSettingsDone)));
                                  }
                                  if (mounted) setState(() {});
                                }
                              },
                            ),
                            const Divider(height: 1),
                            // Phase 20: Group Chat Rooms
                            ListTile(
                              leading: const Icon(Icons.forum_outlined),
                              title: Text(ModStrings.groupChatRooms),
                              subtitle: Text(ModStrings.subGroupChatRooms),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async => GroupChatRoomsDialog.open(context, persistence, favorites),
                            ),
                            // Phase 21: Mesh Topology View
                            ListTile(
                              leading: const Icon(Icons.hub_outlined),
                              title: Text(ModStrings.meshTopologyTitle),
                              subtitle: Text(ModStrings.subMeshTopology),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MeshTopologyView()));
                              },
                            ),
                            // Phase 19: Chat Gradient Sent Bubbles
                            SwitchListTile(
                              secondary: const Icon(Icons.gradient),
                              title: Text(ModStrings.chatGradientSent),
                              subtitle: Text(ModStrings.subChatGradient),
                              value: persistence.isChatGradientSent(),
                              onChanged: (val) async {
                                await persistence.setChatGradientSent(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 19: Chat Background Style
                            ListTile(
                              leading: const Icon(Icons.wallpaper_outlined),
                              title: Text(ModStrings.chatBackgroundStyle),
                              subtitle: Text(ModStrings.subChatBackground),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: persistence.getChatBackgroundStyle(),
                                  underline: const SizedBox.shrink(),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'plain',
                                      child: Text(ModStrings.bgPlain, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'dotted',
                                      child: Text(ModStrings.bgDotted, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'lines',
                                      child: Text(ModStrings.bgLines, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'gradient',
                                      child: Text(ModStrings.bgGradient, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                  ],
                                  onChanged: (val) async {
                                    if (val == null) return;
                                    await persistence.setChatBackgroundStyle(val);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 21: Chat Density (Cozy vs Compact)
                            ListTile(
                              leading: const Icon(Icons.view_agenda_outlined),
                              title: Text(ModStrings.chatDensity),
                              subtitle: Text(ModStrings.subChatDensity),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: persistence.getChatDensity(),
                                  underline: const SizedBox.shrink(),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'cozy',
                                      child: Text(ModStrings.densityCozy, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'compact',
                                      child: Text(ModStrings.densityCompact, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                  ],
                                  onChanged: (val) async {
                                    if (val == null) return;
                                    await persistence.setChatDensity(val);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 21: Swipe-to-Preview Theme & Accent Carousel
                            ThemeAccentCarousel(
                              activeStyle: persistence.getChatBubbleStyle(),
                              onSelectStyle: (style) async {
                                await persistence.setChatBubbleStyle(style);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 17: Live Arabic Font Preview Card
                            ArabicFontPreviewCard(fontFamily: persistence.getArabicFontFamily()),
                            const Divider(height: 1),
                            // Phase 23: Activity Center
                            ListTile(
                              leading: const Icon(Icons.notifications_active_outlined),
                              title: Text(ModStrings.activityCenter),
                              subtitle: Text(ModStrings.subActivityCenter),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async => ActivityCenterDialog.open(context),
                            ),
                            // Phase 23: Global UI Scale (80% to 130%, step 5%, with 100% reset)
                            ListTile(
                              leading: const Icon(Icons.format_size),
                              title: Text(ModStrings.globalUiScale),
                              subtitle: Text(ModStrings.subGlobalUiScale),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 160),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (context.watch(globalUiScaleProvider) != 1.0)
                                      IconButton(
                                        tooltip: ModStrings.resetScale,
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                        icon: const Icon(Icons.restart_alt, size: 18),
                                        onPressed: () async {
                                          await ref.notifier(globalUiScaleProvider).setScale(1.0);
                                          if (mounted) setState(() {});
                                        },
                                      ),
                                    Flexible(
                                      child: DropdownButton<double>(
                                        isExpanded: true,
                                        isDense: true,
                                        value: () {
                                          final raw = context.watch(globalUiScaleProvider);
                                          final snapped = (raw * 20).round() / 20.0;
                                          return snapped.clamp(0.80, 1.30).toDouble();
                                        }(),
                                        underline: const SizedBox.shrink(),
                                        items: [
                                          for (var pct = 80; pct <= 130; pct += 5)
                                            DropdownMenuItem(
                                              value: pct / 100.0,
                                              child: Text('$pct%', maxLines: 1, overflow: TextOverflow.ellipsis),
                                            ),
                                        ],
                                        onChanged: (val) async {
                                          if (val == null) return;
                                          await ref.notifier(globalUiScaleProvider).setScale(val);
                                          if (mounted) setState(() {});
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // Phase 23: Storage Breakdown Analyzer
                            ListTile(
                              leading: const Icon(Icons.pie_chart_outline),
                              title: Text(ModStrings.storageBreakdown),
                              subtitle: Text(ModStrings.subStorageBreakdown),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async => StorageBreakdownDialog.open(context, ref.read(receiveHistoryProvider)),
                            ),
                            // Phase 23: Global Transfer Dashboard
                            ListTile(
                              leading: const Icon(Icons.dashboard_outlined),
                              title: Text(ModStrings.transferDashboard),
                              subtitle: Text(ModStrings.subTransferDashboard),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async => TransferDashboardDialog.open(context, ref.read(receiveHistoryProvider)),
                            ),
                            // Phase 23: Blur in Recents
                            SwitchListTile(
                              secondary: const Icon(Icons.blur_circular),
                              title: Text(ModStrings.blurInRecents),
                              subtitle: Text(ModStrings.subBlurInRecents),
                              value: persistence.isBlurInRecents(),
                              onChanged: (val) async {
                                await persistence.setBlurInRecents(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 24: Alternate App Icon (Android)
                            if (Platform.isAndroid)
                              ListTile(
                                leading: const Icon(Icons.apps_outlined),
                                title: Text(ModStrings.alternateAppIcon),
                                subtitle: Text(ModStrings.subAlternateIcon),
                                trailing: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 145),
                                  child: DropdownButton<String>(
                                    isExpanded: true,
                                    isDense: true,
                                    value: persistence.getSelectedAppIcon(),
                                    underline: const SizedBox.shrink(),
                                    items: [
                                      DropdownMenuItem(
                                        value: 'default',
                                        child: Text(ModStrings.iconDefault, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      ),
                                      DropdownMenuItem(
                                        value: 'amoled',
                                        child: Text(ModStrings.iconAmoled, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      ),
                                      DropdownMenuItem(
                                        value: 'neon',
                                        child: Text(ModStrings.iconNeon, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      ),
                                      DropdownMenuItem(
                                        value: 'minimal',
                                        child: Text(ModStrings.iconMinimal, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      ),
                                    ],
                                    onChanged: (val) async {
                                      if (val == null) return;
                                      await persistence.setSelectedAppIcon(val);
                                      if (mounted) setState(() {});
                                    },
                                  ),
                                ),
                              ),
                            // Phase 25: Scheduled AMOLED Mode
                            SwitchListTile(
                              secondary: const Icon(Icons.dark_mode_outlined),
                              title: Text(ModStrings.scheduledAmoled),
                              subtitle: Text(ModStrings.subScheduledAmoled),
                              value: persistence.isScheduledAmoledEnabled(),
                              onChanged: (val) async {
                                await persistence.setScheduledAmoledEnabled(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 25: RAM-Only Quick Transfer
                            SwitchListTile(
                              secondary: const Icon(Icons.memory_outlined),
                              title: Text(ModStrings.ramOnlyMode),
                              subtitle: Text(ModStrings.ramOnlyModeDesc),
                              value: persistence.isRamOnlyTempMode(),
                              onChanged: (val) async {
                                await persistence.setRamOnlyTempMode(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 25: Offline FAQ & Guide
                            ListTile(
                              leading: const Icon(Icons.help_outline),
                              title: Text(ModStrings.offlineFaqTitle),
                              subtitle: Text(ModStrings.subOfflineFaq),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async => OfflineFaqDialog.open(context),
                            ),
                            const Divider(height: 1),
                            // Phase 26: Conflict Suffix Style
                            ListTile(
                              leading: const Icon(Icons.copy_all_outlined),
                              title: Text(ModStrings.conflictSuffixLabel),
                              subtitle: Text(ModStrings.subConflictSuffix),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: persistence.getConflictSuffixStyle(),
                                  underline: const SizedBox.shrink(),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'number',
                                      child: Text(ModStrings.suffixNumber, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'date',
                                      child: Text(ModStrings.suffixDate, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                  ],
                                  onChanged: (val) async {
                                    if (val == null) return;
                                    await persistence.setConflictSuffixStyle(val);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 26: Timestamp Format
                            ListTile(
                              leading: const Icon(Icons.schedule),
                              title: Text(ModStrings.timestampFormatLabel),
                              subtitle: Text(ModStrings.subTimestampFormat),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: persistence.getTimestampFormat(),
                                  underline: const SizedBox.shrink(),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'exact24',
                                      child: Text(ModStrings.tsExact24, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'exact12',
                                      child: Text(ModStrings.tsExact12, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'relative',
                                      child: Text(ModStrings.tsRelative, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                  ],
                                  onChanged: (val) async {
                                    if (val == null) return;
                                    await persistence.setTimestampFormat(val);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 26: Thermal Guard (Android)
                            if (Platform.isAndroid)
                              SwitchListTile(
                                secondary: const Icon(Icons.thermostat_outlined),
                                title: Text(ModStrings.thermalGuardLabel),
                                subtitle: Text(ModStrings.subThermalGuard),
                                value: persistence.isThermalGuardEnabled(),
                                onChanged: (val) async {
                                  await persistence.setThermalGuardEnabled(val);
                                  if (mounted) setState(() {});
                                },
                              ),
                            // Phase 26: Secure Wipe Temp Files
                            SwitchListTile(
                              secondary: const Icon(Icons.cleaning_services),
                              title: Text(ModStrings.secureWipeLabel),
                              subtitle: Text(ModStrings.subSecureWipe),
                              value: persistence.isSecureWipeEnabled(),
                              onChanged: (val) async {
                                await persistence.setSecureWipeEnabled(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 26: Windows Firewall Helper
                            if (Platform.isWindows)
                              ListTile(
                                leading: const Icon(Icons.security_outlined),
                                title: Text(ModStrings.fixFirewall),
                                subtitle: Text(ModStrings.subFixFirewall),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () async {
                                  final ok = await WindowsFirewallHelper.addPortRules(port: ref.read(settingsProvider).port);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(ok ? ModStrings.firewallApplied : ModStrings.firewallFailed)),
                                    );
                                  }
                                },
                              ),
                            // Phase 26: Keyboard Shortcuts Cheat Sheet
                            ListTile(
                              leading: const Icon(Icons.keyboard_outlined),
                              title: Text(ModStrings.shortcutsCheatSheet),
                              subtitle: Text(ModStrings.subShortcutsCheatSheet),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async => ShortcutsCheatSheetDialog.open(context),
                            ),
                            const Divider(height: 1),
                            // Phase 27: Daily LAN Data Counter
                            ListTile(
                              leading: const Icon(Icons.today_outlined),
                              title: Text(ModStrings.dailyDataCounter),
                              subtitle: Text(
                                ModStrings.dailyDataSummary(
                                  persistence.getDailySentBytes().asReadableFileSize,
                                  persistence.getDailyReceivedBytes().asReadableFileSize,
                                ),
                              ),
                            ),
                            // Phase 27: Duplicate File Scanner
                            ListTile(
                              leading: const Icon(Icons.find_in_page_outlined),
                              title: Text(ModStrings.duplicateScanner),
                              subtitle: Text(ModStrings.subDuplicateScanner),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final configured = ref.read(settingsProvider).destination;
                                final dest = (configured != null && configured.isNotEmpty) ? configured : await getDefaultDestinationDirectory();
                                if (context.mounted && dest.isNotEmpty) {
                                  await DuplicateScannerDialog.open(context, dest);
                                }
                              },
                            ),
                            SwitchListTile(
                              secondary: const Icon(Icons.cloud_download_outlined),
                              title: Text(ModStrings.chatMediaAutoDownloadLabel),
                              subtitle: Text(ModStrings.chatMediaAutoDownloadSub),
                              value: persistence.getChatMediaAutoDownload(),
                              onChanged: (val) async {
                                await persistence.setChatMediaAutoDownload(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            SwitchListTile(
                              secondary: const Icon(Icons.warning_amber_rounded),
                              title: Text(ModStrings.askBeforePermanentDelete),
                              subtitle: Text(ModStrings.askBeforePermanentDeleteSub),
                              value: persistence.getConfirmBeforePermanentDelete(),
                              onChanged: (val) async {
                                await persistence.setConfirmBeforePermanentDelete(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            ExpansionTile(
                              leading: const Icon(Icons.open_in_browser_outlined),
                              title: Text(ModStrings.mediaOpenBehaviorTitle),
                              subtitle: Text(ModStrings.mediaOpenBehaviorSub),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                  child: Wrap(
                                    spacing: 8,
                                    children: [
                                      FilledButton.tonalIcon(
                                        onPressed: () async {
                                          await persistence.setAllOpenInApp(true);
                                          if (mounted) setState(() {});
                                        },
                                        icon: const Icon(Icons.apps_rounded, size: 16),
                                        label: Text(ModStrings.allInApp),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () async {
                                          await persistence.setAllOpenInApp(false);
                                          if (mounted) setState(() {});
                                        },
                                        icon: const Icon(Icons.open_in_new, size: 16),
                                        label: Text(ModStrings.allExternal),
                                      ),
                                    ],
                                  ),
                                ),
                                for (final item in [
                                  (
                                    icon: Icons.mic_none,
                                    title: ModStrings.openTypeAudio,
                                    value: persistence.getOpenAudioInApp(),
                                    onChanged: (bool v) => persistence.setOpenAudioInApp(v),
                                  ),
                                  (
                                    icon: Icons.image_outlined,
                                    title: ModStrings.openTypeImages,
                                    value: persistence.getOpenImagesInApp(),
                                    onChanged: (bool v) => persistence.setOpenImagesInApp(v),
                                  ),
                                  (
                                    icon: Icons.play_circle_outline,
                                    title: ModStrings.openTypeVideos,
                                    value: persistence.getOpenVideosInApp(),
                                    onChanged: (bool v) => persistence.setOpenVideosInApp(v),
                                  ),
                                  (
                                    icon: Icons.picture_as_pdf_outlined,
                                    title: ModStrings.openTypePdf,
                                    value: persistence.getOpenPdfInApp(),
                                    onChanged: (bool v) => persistence.setOpenPdfInApp(v),
                                  ),
                                  (
                                    icon: Icons.code_rounded,
                                    title: ModStrings.openTypeCodeText,
                                    value: persistence.getOpenCodeTextInApp(),
                                    onChanged: (bool v) => persistence.setOpenCodeTextInApp(v),
                                  ),
                                  (
                                    icon: Icons.folder_zip_outlined,
                                    title: ModStrings.openTypeZip,
                                    value: persistence.getOpenZipInApp(),
                                    onChanged: (bool v) => persistence.setOpenZipInApp(v),
                                  ),
                                  (
                                    icon: Icons.link_rounded,
                                    title: ModStrings.openTypeLinks,
                                    value: persistence.getOpenLinksInApp(),
                                    onChanged: (bool v) => persistence.setOpenLinksInApp(v),
                                  ),
                                ])
                                  SwitchListTile(
                                    dense: true,
                                    secondary: Icon(item.icon, size: 20),
                                    title: Text(item.title),
                                    subtitle: Text(item.value ? ModStrings.openInAppLabel : ModStrings.openExternalLabel),
                                    value: item.value,
                                    onChanged: (val) async {
                                      await item.onChanged(val);
                                      if (mounted) setState(() {});
                                    },
                                  ),
                              ],
                            ),
                            // Distinct Notification Sounds: Chat Messages vs. File Transfers
                            SwitchListTile(
                              secondary: const Icon(Icons.chat_bubble_outline),
                              title: Text(ModStrings.chatMessageSoundLabel),
                              subtitle: Text(ModStrings.chatMessageSoundSub),
                              value: persistence.isChatMessageSound(),
                              onChanged: (val) async {
                                await persistence.setChatMessageSound(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            SwitchListTile(
                              secondary: const Icon(Icons.notifications_active_outlined),
                              title: Text(ModStrings.transferSoundLabel),
                              subtitle: Text(ModStrings.transferSoundSub),
                              value: persistence.isTransferCompleteSound(),
                              onChanged: (val) async {
                                await persistence.setTransferCompleteSound(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 27: Alert Tone Selector
                            ListTile(
                              leading: const Icon(Icons.music_note_outlined),
                              title: Text(ModStrings.alertToneLabel),
                              subtitle: Text(ModStrings.subAlertTone),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: persistence.getAlertTone(),
                                  underline: const SizedBox.shrink(),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'default',
                                      child: Text('Default', maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'chime',
                                      child: Text('Chime', maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'soft',
                                      child: Text('Soft', maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    DropdownMenuItem(
                                      value: 'ping',
                                      child: Text('Ping', maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                  ],
                                  onChanged: (val) async {
                                    if (val == null) return;
                                    await persistence.setAlertTone(val);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 27: Start Minimized to Tray (Windows)
                            if (Platform.isWindows)
                              SwitchListTile(
                                secondary: const Icon(Icons.minimize),
                                title: Text(ModStrings.startMinimizedTray),
                                subtitle: Text(ModStrings.subStartMinimizedTray),
                                value: persistence.isStartMinimizedToTray(),
                                onChanged: (val) async {
                                  await persistence.setStartMinimizedToTray(val);
                                  if (mounted) setState(() {});
                                },
                              ),
                            // Phase 28: Encrypted Text QR
                            ListTile(
                              leading: const Icon(Icons.qr_code_outlined),
                              title: Text(ModStrings.encryptedQrTitle),
                              subtitle: Text(ModStrings.subEncryptedQr),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async => EncryptedQrDialog.open(context),
                            ),
                            // Phase 28: Auto-Hide Stale Peers
                            ListTile(
                              leading: const Icon(Icons.visibility_outlined),
                              title: Text(ModStrings.autoHideStalePeers),
                              subtitle: Text(ModStrings.subAutoHideStale),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 145),
                                child: DropdownButton<int>(
                                  isExpanded: true,
                                  isDense: true,
                                  value: const [0, 5, 15].contains(persistence.getAutoHideStalePeersMinutes())
                                      ? persistence.getAutoHideStalePeersMinutes()
                                      : 5,
                                  underline: const SizedBox.shrink(),
                                  items: const [
                                    DropdownMenuItem(value: 0, child: Text('Off', maxLines: 1, overflow: TextOverflow.ellipsis)),
                                    DropdownMenuItem(value: 5, child: Text('5 min', maxLines: 1, overflow: TextOverflow.ellipsis)),
                                    DropdownMenuItem(value: 15, child: Text('15 min', maxLines: 1, overflow: TextOverflow.ellipsis)),
                                  ],
                                  onChanged: (val) async {
                                    if (val == null) return;
                                    await persistence.setAutoHideStalePeersMinutes(val);
                                    if (mounted) setState(() {});
                                  },
                                ),
                              ),
                            ),
                            // Phase 29: Hide File Extensions
                            SwitchListTile(
                              secondary: const Icon(Icons.label_off_outlined),
                              title: Text(ModStrings.hideFileExtensions),
                              subtitle: Text(ModStrings.subHideExtensions),
                              value: persistence.isHideFileExtensions(),
                              onChanged: (val) async {
                                await persistence.setHideFileExtensions(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 29: Ephemeral Transfer Mode
                            SwitchListTile(
                              secondary: const Icon(Icons.auto_delete_outlined),
                              title: Text(ModStrings.ephemeralTransfer),
                              subtitle: Text(ModStrings.subEphemeralTransfer),
                              value: persistence.isEphemeralTransferMode(),
                              onChanged: (val) async {
                                await persistence.setEphemeralTransferMode(val);
                                if (mounted) setState(() {});
                              },
                            ),
                            // Wired Helper Actions: ConflictSuffixHelper, BandwidthTrackerHelper, AutoExtractZipHelper, DuplicateDetectionHelper
                            ListTile(
                              leading: const Icon(Icons.drive_file_rename_outline),
                              title: Text(ModStrings.previewConflictSuffix),
                              subtitle: Text(ModStrings.subPreviewConflictSuffix),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final style = persistence.getConflictSuffixStyle();
                                final sample = await ConflictSuffixHelper.resolveUniquePath(
                                  '${Directory.systemTemp.path}/vesec_sample.pdf',
                                  style: style,
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$style → $sample')));
                                }
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.data_usage_outlined),
                              title: Text(ModStrings.bandwidthOverview),
                              subtitle: Text(ModStrings.subBandwidthOverview),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final stats = BandwidthTrackerHelper.loadAll(persistence);
                                if (!context.mounted) return;
                                if (stats.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.bandwidthOverviewEmpty)));
                                  return;
                                }
                                await showDialog<void>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: Text(ModStrings.bandwidthOverview),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        for (final e in stats.entries)
                                          Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 2),
                                            child: Text(
                                              '${e.key}: ↑ ${e.value.sentBytes.asReadableFileSize} • ↓ ${e.value.receivedBytes.asReadableFileSize}',
                                            ),
                                          ),
                                      ],
                                    ),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
                                    ],
                                  ),
                                );
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.folder_zip_outlined),
                              title: Text(ModStrings.extractZipFile),
                              subtitle: Text(ModStrings.subExtractZipFile),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['zip']);
                                final zipPath = picked?.files.firstOrNull?.path;
                                if (zipPath == null) return;
                                final out = await AutoExtractZipHelper.extractIfZip(zipPath, deleteZipAfter: false);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(out != null ? ModStrings.zipExtractedTo(out) : ModStrings.zipExtractFailed)),
                                  );
                                }
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.find_in_page_outlined),
                              title: Text(ModStrings.checkRecentDuplicate),
                              subtitle: Text(ModStrings.subCheckRecentDuplicate),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                final history = ref.read(receiveHistoryProvider);
                                if (history.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.noRecentDuplicate)));
                                  return;
                                }
                                final latest = history.first;
                                final dup = DuplicateDetectionHelper.findRecentDuplicate(
                                  history: history.skip(1).toList(),
                                  fileName: latest.fileName,
                                  fileSize: latest.fileSize,
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(dup != null ? ModStrings.recentDuplicateFound(dup.fileName) : ModStrings.noRecentDuplicate)),
                                );
                              },
                            ),
                            // Phase 24: Panic / Stop All
                            ListTile(
                              leading: const Icon(Icons.stop_circle_outlined, color: Colors.redAccent),
                              title: Text(
                                ModStrings.panicStopAll,
                                style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(ModStrings.subPanicStopAll),
                              onTap: () async {
                                await persistence.setWatchFolderEnabled(false);
                                await persistence.setSnoozeUntilMs(0);
                                await stopAudioFile();
                                await cancelVoiceRecording();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.panicStoppedMsg)));
                                }
                                if (mounted) setState(() {});
                              },
                            ),
                            // Phase 23: Lightweight Diagnostics Footer
                            InkWell(
                              onTap: () async {
                                final settings = ref.read(settingsProvider);
                                final line =
                                    'VeSec • ${Platform.operatingSystem} • Port ${settings.port} • Profile: ${persistence.getActiveProfile()}';
                                await Clipboard.setData(ClipboardData(text: line));
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ModStrings.diagnosticsCopied)));
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    '${ModStrings.diagnosticsFooterLabel} • ${Platform.operatingSystem} • Port ${ref.read(settingsProvider).port}',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey, fontSize: 11),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
