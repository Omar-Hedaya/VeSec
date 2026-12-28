import 'package:flutter/material.dart';
import 'package:localsend_app/provider/animation_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Lightweight staggered fade + slide entry animation for list items.
/// Automatically skips animation when the user disables animations in Settings.
class StaggeredEntry extends StatelessWidget {
  final int index;
  final Widget child;
  final Duration duration;

  const StaggeredEntry({
    required this.index,
    required this.child,
    this.duration = const Duration(milliseconds: 260),
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final animationsEnabled = context.watch(animationProvider);
    if (!animationsEnabled) {
      return child;
    }

    // Cap the stagger index so long lists stay snappy and responsive.
    final delayFactor = index.clamp(0, 8);
    final totalDuration = Duration(milliseconds: duration.inMilliseconds + delayFactor * 35);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: totalDuration,
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 14),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
