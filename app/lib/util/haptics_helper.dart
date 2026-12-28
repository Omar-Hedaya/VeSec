import 'package:flutter/services.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Plays subtle haptic feedback when enabled in Settings.
class ModHaptics {
  ModHaptics._();

  static void light(Ref ref) {
    if (ref.read(settingsProvider).enableHaptics) {
      HapticFeedback.lightImpact(); // ignore: discarded_futures
    }
  }

  static void selection(Ref ref) {
    if (ref.read(settingsProvider).enableHaptics) {
      HapticFeedback.selectionClick(); // ignore: discarded_futures
    }
  }

  static void medium(Ref ref) {
    if (ref.read(settingsProvider).enableHaptics) {
      HapticFeedback.mediumImpact(); // ignore: discarded_futures
    }
  }
}
