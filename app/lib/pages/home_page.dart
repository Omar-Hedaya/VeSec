import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/config/init.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/pages/receive_history_page.dart';
import 'package:localsend_app/pages/tabs/ai_tab.dart';
import 'package:localsend_app/pages/tabs/chat_tab.dart';
import 'package:localsend_app/pages/tabs/receive_tab.dart';
import 'package:localsend_app/pages/tabs/send_tab.dart';
import 'package:localsend_app/pages/tabs/settings_tab.dart';
import 'package:localsend_app/provider/animation_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/provider/tv_provider.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:localsend_app/util/native/android_mod_channel.dart';
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/util/schema_health_check_helper.dart';
import 'package:localsend_app/util/update_checker_helper.dart';
import 'package:localsend_app/widget/dialogs/command_palette_dialog.dart';
import 'package:localsend_app/widget/dialogs/scheduled_send_dialog.dart';
import 'package:localsend_app/widget/dialogs/shortcuts_cheat_sheet_dialog.dart';
import 'package:localsend_app/widget/dialogs/vesec_onboarding_dialog.dart';
import 'package:localsend_app/widget/responsive_builder.dart';
import 'package:localsend_app/widget/tv_focus_ring.dart';
import 'package:localsend_app/widget/tv_side_menu_focus.dart';
import 'package:localsend_app/widget/vesec_splash_screen.dart';
import 'package:localsend_app/widget/vesec_update_banner.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

enum HomeTab {
  ai(Icons.auto_awesome),
  receive(Icons.wifi),
  send(Icons.send),
  chat(Icons.chat_bubble_outline),
  settings(Icons.settings)
  ;

  const HomeTab(this.icon);

  final IconData icon;

  String get label {
    switch (this) {
      case HomeTab.ai:
        return ModStrings.aiTab;
      case HomeTab.receive:
        return t.receiveTab.title;
      case HomeTab.send:
        return t.sendTab.title;
      case HomeTab.chat:
        return ModStrings.chatTab;
      case HomeTab.settings:
        return t.settingsTab.title;
    }
  }
}

class HomePage extends StatefulWidget {
  final HomeTab initialTab;

  /// It is important for the initializing step
  /// because the first init clears the cache
  final bool appStart;

  /// Opens the receive history screen immediately after app launch.
  final bool openHistoryOnStart;

  const HomePage({
    required this.initialTab,
    required this.appStart,
    this.openHistoryOnStart = false,
    super.key,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with Refena {
  bool _dragAndDropIndicator = false;
  DateTime? _lastBackPressed;
  late bool _showSplash = widget.appStart;
  UpdateCheckResult? _availableUpdate;

  @override
  void initState() {
    super.initState();

    if (widget.appStart) {
      Future<void>.delayed(const Duration(milliseconds: 700), () {
        if (mounted && _showSplash) {
          setState(() => _showSplash = false);
        }
      });
    }

    ensureRef((ref) async {
      ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(widget.initialTab));
      await postInit(context, ref, widget.appStart);
      final persistence = ref.read(persistenceProvider);
      if (Platform.isAndroid) {
        setUpdateNotificationActionHandler((action, version) {
          if (action == 'dismiss' && version.isNotEmpty) {
            // ignore: discarded_futures
            persistence.setDismissedUpdateVersion(version);
            if (mounted && _availableUpdate?.latestVersion == version) {
              setState(() => _availableUpdate = null);
            }
          }
        });
      }
      try {
        await SchemaHealthCheckHelper.run(persistence);
      } catch (_) {}
      if (Platform.isAndroid) {
        try {
          await _handleDirectSendIntent(ref);
        } catch (_) {}
      }
      if (widget.openHistoryOnStart && mounted) {
        // ignore: unawaited_futures
        context.push(() => const ReceiveHistoryPage());
      } else if (!persistence.isVesecOnboardingShown() && mounted) {
        await persistence.setVesecOnboardingShown(true);
        if (mounted) {
          // ignore: unawaited_futures
          VesecOnboardingDialog.open(context);
        }
      }
      if (widget.appStart) {
        // ignore: unawaited_futures
        _verifyPendingUpdate(persistence);
        // ignore: unawaited_futures
        _checkForUpdatesOnStartup(persistence);
      }
    });
  }

  Future<void> _verifyPendingUpdate(PersistenceService persistence) async {
    try {
      final pending = persistence.getPendingUpdate();
      if (pending == null) return;
      await persistence.clearPendingUpdate();
      final current = await UpdateCheckerHelper.getRunningVersionInfo();
      if (!mounted) return;
      final applied =
          (pending.targetVersionCode > 0 && current.versionCode >= pending.targetVersionCode) ||
          (pending.fromVersionCode > 0 && current.versionCode > pending.fromVersionCode) ||
          (pending.targetVersion.isNotEmpty && current.version == pending.targetVersion);
      if (applied) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green.shade700,
            content: Text(ModStrings.updateAppliedSuccess(current.version.isNotEmpty ? current.version : pending.targetVersion)),
            duration: const Duration(seconds: 5),
          ),
        );
      } else {
        final localAppData = Platform.environment['LOCALAPPDATA'] ?? '%LOCALAPPDATA%';
        final logPath = '$localAppData\\VeSec\\update.log';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent.shade700,
            content: Text(ModStrings.updateNotAppliedWarning(logPath)),
            duration: const Duration(seconds: 8),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _checkForUpdatesOnStartup(PersistenceService persistence) async {
    try {
      const cooldownMs = 24 * 60 * 60 * 1000;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (nowMs - persistence.getLastUpdateCheckMs() < cooldownMs) {
        return;
      }
      final result = await UpdateCheckerHelper.checkLatest();
      if (result.status == UpdateCheckStatus.updateAvailable ||
          result.status == UpdateCheckStatus.upToDate ||
          result.status == UpdateCheckStatus.noReleasePublished) {
        await persistence.setLastUpdateCheckMs(nowMs);
      }
      if (!mounted || result.status != UpdateCheckStatus.updateAvailable || !result.hasUpdate) {
        return;
      }
      if (persistence.getDismissedUpdateVersion() == result.latestVersion) {
        return;
      }
      setState(() => _availableUpdate = result);
      if (Platform.isAndroid) {
        await showUpdateNotification(
          title: ModStrings.updateAvailable(result.displayVersionLabel),
          body: '${result.currentVersion} → ${result.displayVersionLabel}',
          version: result.latestVersion,
          updateLabel: ModStrings.updateNow,
          dismissLabel: '× ${ModStrings.dismiss}',
        );
      }
    } catch (_) {}
  }

  Future<void> _handleDirectSendIntent(Ref ref) async {
    final payload = await consumeDirectSendIntent();
    if (payload == null) return;

    if (payload.filePath != null && payload.filePath!.isNotEmpty) {
      final file = File(payload.filePath!);
      if (await file.exists()) {
        await ref
            .redux(selectedSendingFilesProvider)
            .dispatchAsync(
              AddFilesAction(
                files: [file],
                converter: CrossFileConverters.convertFile,
              ),
            );
      }
    } else if (payload.text != null && payload.text!.isNotEmpty) {
      ref.redux(selectedSendingFilesProvider).dispatch(AddMessageAction(message: payload.text!));
    } else {
      return;
    }

    ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(HomeTab.send));

    final targetQuery = payload.targetIp ?? payload.targetAlias;
    if (targetQuery == null || targetQuery.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ModStrings.directSendReady)),
        );
      }
      return;
    }

    final devices = ref.read(nearbyDevicesProvider).devices.values;
    final match = devices.where((d) {
      if (payload.targetIp != null && payload.targetIp!.isNotEmpty && d.ip == payload.targetIp) return true;
      if (payload.targetAlias != null && payload.targetAlias!.isNotEmpty && d.alias.toLowerCase() == payload.targetAlias!.toLowerCase()) {
        return true;
      }
      return false;
    }).firstOrNull;

    if (match != null) {
      final files = ref.read(selectedSendingFilesProvider);
      if (files.isNotEmpty) {
        await ref.notifier(sendProvider).startSession(target: match, files: files, background: false);
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ModStrings.directSendTargetNotFound(targetQuery))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    Translations.of(context); // rebuild on locale change
    final vm = context.watch(homePageControllerProvider);

    return Stack(
      children: [
        PopScope(
          canPop: !checkPlatform([TargetPlatform.android]),
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || !checkPlatform([TargetPlatform.android])) {
              return;
            }
            final now = DateTime.now();
            if (_lastBackPressed == null || now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
              _lastBackPressed = now;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(ModStrings.pressBackAgainToExit),
                  duration: const Duration(seconds: 2),
                ),
              );
              return;
            }
            // ignore: discarded_futures
            SystemNavigator.pop();
          },
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => vm.changeTab(HomeTab.receive),
              const SingleActivator(LogicalKeyboardKey.digit2, control: true): () => vm.changeTab(HomeTab.send),
              const SingleActivator(LogicalKeyboardKey.digit3, control: true): () => vm.changeTab(HomeTab.chat),
              const SingleActivator(LogicalKeyboardKey.digit4, control: true): () => vm.changeTab(HomeTab.settings),
              const SingleActivator(LogicalKeyboardKey.digit5, control: true): () => vm.changeTab(HomeTab.ai),
              const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
                // ignore: discarded_futures
                context.push(() => const ReceiveHistoryPage());
              },
              const SingleActivator(LogicalKeyboardKey.keyV, control: true): () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                final text = data?.text?.trim();
                if (text == null || text.isEmpty) return;
                ref.redux(selectedSendingFilesProvider).dispatch(AddMessageAction(message: text));
                vm.changeTab(HomeTab.send);
              },
              const SingleActivator(LogicalKeyboardKey.keyK, control: true): () {
                // ignore: discarded_futures
                CommandPaletteDialog.open(context, [
                  PaletteCommand(icon: Icons.auto_awesome, label: ModStrings.aiTab, onRun: () => vm.changeTab(HomeTab.ai)),
                  PaletteCommand(icon: Icons.wifi, label: t.receiveTab.title, onRun: () => vm.changeTab(HomeTab.receive)),
                  PaletteCommand(icon: Icons.send, label: t.sendTab.title, onRun: () => vm.changeTab(HomeTab.send)),
                  PaletteCommand(icon: Icons.chat_bubble_outline, label: ModStrings.chatTab, onRun: () => vm.changeTab(HomeTab.chat)),
                  PaletteCommand(icon: Icons.settings, label: t.settingsTab.title, onRun: () => vm.changeTab(HomeTab.settings)),
                  PaletteCommand(
                    icon: Icons.history,
                    label: ModStrings.openHistoryAction,
                    onRun: () => context.push(() => const ReceiveHistoryPage()),
                  ),
                  PaletteCommand(
                    icon: Icons.schedule_send_outlined,
                    label: ModStrings.openScheduledAction,
                    onRun: () => ScheduledSendDialog.open(context),
                  ),
                ]);
              },
              const SingleActivator(LogicalKeyboardKey.slash, control: true): () {
                // ignore: discarded_futures
                ShortcutsCheatSheetDialog.open(context);
              },
            },
            child: DropTarget(
              onDragEntered: (_) {
                setState(() {
                  _dragAndDropIndicator = true;
                });
              },
              onDragExited: (_) {
                setState(() {
                  _dragAndDropIndicator = false;
                });
              },
              onDragDone: (event) async {
                if (mounted) {
                  setState(() => _dragAndDropIndicator = false);
                }
                if (vm.currentTab == HomeTab.chat || vm.currentTab == HomeTab.ai) {
                  return;
                }
                // the drop may contain a mix of files and directories
                final droppedDirectories = event.files.where((file) => Directory(file.path).existsSync()).toList();
                final droppedFiles = event.files.where((file) => !Directory(file.path).existsSync()).toList();

                for (final directory in droppedDirectories) {
                  await ref.redux(selectedSendingFilesProvider).dispatchAsync(AddDirectoryAction(directory.path));
                }

                if (droppedFiles.isNotEmpty) {
                  await ref
                      .redux(selectedSendingFilesProvider)
                      .dispatchAsync(
                        AddFilesAction(
                          files: droppedFiles,
                          converter: CrossFileConverters.convertXFile,
                        ),
                      );
                }
                vm.changeTab(HomeTab.send);
              },
              child: ResponsiveBuilder(
                builder: (sizingInformation) {
                  return Scaffold(
                    body: TvSideMenuFocus(
                      selectedIndex: vm.currentTab.index,
                      menu: sizingInformation.isMobile
                          ? null
                          : NavigationRail(
                              selectedIndex: vm.currentTab.index,
                              onDestinationSelected: (index) => vm.changeTab(HomeTab.values[index]),
                              extended: sizingInformation.isDesktop,
                              backgroundColor: Theme.of(context).cardColorWithElevation,
                              leading: sizingInformation.isDesktop
                                  ? const Column(
                                      children: [
                                        SizedBox(height: 20),
                                        Text(
                                          'VeSec',
                                          style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                                          textAlign: TextAlign.center,
                                        ),
                                        SizedBox(height: 20),
                                      ],
                                    )
                                  : null,
                              destinations: HomeTab.values.map((tab) {
                                return NavigationRailDestination(
                                  // The initial tab, not the current one: the tab is only set after the first frame.
                                  icon: _RailIcon(icon: tab.icon, autofocus: tab == widget.initialTab),
                                  label: Text(tab.label),
                                );
                              }).toList(),
                            ),
                      page: SafeArea(
                        left: sizingInformation.isMobile,
                        child: Column(
                          children: [
                            if (_availableUpdate != null)
                              VesecUpdateBanner(
                                update: _availableUpdate!,
                                onDismiss: () {
                                  final dismissedVersion = _availableUpdate?.latestVersion;
                                  if (dismissedVersion != null) {
                                    // ignore: discarded_futures
                                    ref.read(persistenceProvider).setDismissedUpdateVersion(dismissedVersion);
                                  }
                                  if (mounted) {
                                    setState(() => _availableUpdate = null);
                                  }
                                },
                              ),
                            Expanded(
                              child: Stack(
                                children: [
                                  Consumer(
                                    builder: (context, ref) {
                                      final animations = ref.watch(animationProvider);
                                      final tabWidget = KeyedSubtree(
                                        key: ValueKey(vm.currentTab),
                                        child: switch (vm.currentTab) {
                                          HomeTab.ai => const AiTab(),
                                          HomeTab.receive => const ReceiveTab(),
                                          HomeTab.send => const SendTab(),
                                          HomeTab.chat => const ChatTab(),
                                          HomeTab.settings => const SettingsTab(),
                                        },
                                      );
                                      if (!animations) {
                                        return tabWidget;
                                      }
                                      return AnimatedSwitcher(
                                        duration: const Duration(milliseconds: 220),
                                        switchInCurve: Curves.easeOutCubic,
                                        switchOutCurve: Curves.easeInCubic,
                                        transitionBuilder: (child, animation) {
                                          return FadeTransition(
                                            opacity: animation,
                                            child: SlideTransition(
                                              position: Tween<Offset>(
                                                begin: const Offset(0, 0.025),
                                                end: Offset.zero,
                                              ).animate(animation),
                                              child: child,
                                            ),
                                          );
                                        },
                                        child: tabWidget,
                                      );
                                    },
                                  ),
                                  if (_dragAndDropIndicator && vm.currentTab != HomeTab.chat && vm.currentTab != HomeTab.ai)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: Container(
                                          margin: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.92),
                                            borderRadius: BorderRadius.circular(18),
                                            border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2),
                                          ),
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.file_download, size: 96, color: Theme.of(context).colorScheme.primary),
                                              const SizedBox(height: 20),
                                              Text(
                                                t.sendTab.placeItems,
                                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                                  color: Theme.of(context).colorScheme.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    bottomNavigationBar: sizingInformation.isMobile
                        ? SafeArea(
                            top: false,
                            child: Container(
                              margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF0A0A0A)
                                    : Theme.of(context).colorScheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white.withValues(alpha: 0.10)
                                      : Colors.black.withValues(alpha: 0.08),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.55 : 0.12),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(28),
                                child: NavigationBarTheme(
                                  data: NavigationBarThemeData(
                                    height: 64,
                                    backgroundColor: Colors.transparent,
                                    surfaceTintColor: Colors.transparent,
                                    indicatorColor: const Color(0xFF00E5FF).withValues(alpha: 0.18),
                                    iconTheme: WidgetStateProperty.resolveWith((states) {
                                      if (states.contains(WidgetState.selected)) {
                                        return const IconThemeData(color: Color(0xFF00E5FF));
                                      }
                                      return IconThemeData(
                                        color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black54,
                                      );
                                    }),
                                    labelTextStyle: WidgetStateProperty.resolveWith((states) {
                                      final selected = states.contains(WidgetState.selected);
                                      return TextStyle(
                                        fontSize: 11,
                                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                        color: selected
                                            ? const Color(0xFF00E5FF)
                                            : (Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black54),
                                      );
                                    }),
                                  ),
                                  child: MediaQuery.withClampedTextScaling(
                                    maxScaleFactor: 1.15,
                                    child: NavigationBar(
                                      selectedIndex: vm.currentTab.index,
                                      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                                      onDestinationSelected: (index) => vm.changeTab(HomeTab.values[index]),
                                      destinations: HomeTab.values.map((tab) {
                                        return NavigationDestination(icon: Icon(tab.icon), label: tab.label);
                                      }).toList(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        : null,
                  );
                },
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !_showSplash,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: _showSplash ? const VesecSplashScreen(key: ValueKey('vesec_splash')) : const SizedBox.shrink(key: ValueKey('vesec_done')),
            ),
          ),
        ),
      ],
    );
  }
}

/// [NavigationRail] has no focus style, so on TV the icon draws the ring around the indicator it is centered in.
class _RailIcon extends StatefulWidget {
  final IconData icon;

  /// On TV, focuses this item when the page opens with nothing focused, so that the first key press starts from the menu.
  /// Otherwise the first Down goes to the topmost control, such as the History button of the Receive tab.
  final bool autofocus;

  const _RailIcon({required this.icon, required this.autofocus});

  @override
  State<_RailIcon> createState() => _RailIconState();
}

class _RailIconState extends State<_RailIcon> {
  bool _didAutofocus = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.autofocus && !_didAutofocus && context.ref.read(tvProvider)) {
      _didAutofocus = true;
      // The destination's ink well owns the focus node; like Focus.autofocus, this only applies if nothing else has focus.
      FocusScope.of(context).autofocus(Focus.of(context));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // The size of the Material 3 rail indicator, which is laid out the same size around the icon anyway.
      width: 56,
      height: 32,
      child: TvFocusRing(
        shape: const StadiumBorder(),
        child: Center(child: Icon(widget.icon)),
      ),
    );
  }
}
