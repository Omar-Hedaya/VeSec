import 'dart:async';

import 'package:flutter/material.dart';
import 'package:localsend_app/util/mod_strings.dart';

/// Requires holding for 1.5 seconds (with a visual circular progress ring)
/// to trigger cancellation, preventing accidental taps on large transfers.
class LongPressCancelButton extends StatefulWidget {
  final VoidCallback onConfirmCancel;

  const LongPressCancelButton({required this.onConfirmCancel, super.key});

  @override
  State<LongPressCancelButton> createState() => _LongPressCancelButtonState();
}

class _LongPressCancelButtonState extends State<LongPressCancelButton> {
  Timer? _timer;
  double _progress = 0;

  void _startHold() {
    _timer?.cancel();
    _progress = 0;
    const stepMs = 50;
    const totalMs = 1500;
    _timer = Timer.periodic(const Duration(milliseconds: stepMs), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _progress = (_progress + stepMs / totalMs).clamp(0.0, 1.0));
      if (_progress >= 1.0) {
        t.cancel();
        widget.onConfirmCancel();
      }
    });
  }

  void _cancelHold() {
    _timer?.cancel();
    if (mounted) setState(() => _progress = 0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: (_) => _startHold(),
      onLongPressEnd: (_) => _cancelHold(),
      onLongPressCancel: _cancelHold,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.red.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                value: _progress == 0 ? 0.0 : _progress,
                strokeWidth: 2.5,
                color: Colors.red,
                backgroundColor: Colors.red.withValues(alpha: 0.15),
              ),
            ),
            const SizedBox(width: 8),
            Text(ModStrings.holdToCancel, style: const TextStyle(color: Colors.red)),
          ],
        ),
      ),
    );
  }
}
