import 'package:flutter/material.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// One-time dismissible quick-tip banner persisted per [tipKey] (`send`, `chat`, `history`).
class QuickTipBanner extends StatefulWidget {
  final String tipKey;
  final String message;

  const QuickTipBanner({required this.tipKey, required this.message, super.key});

  @override
  State<QuickTipBanner> createState() => _QuickTipBannerState();
}

class _QuickTipBannerState extends State<QuickTipBanner> with Refena {
  bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    final persistence = ref.read(persistenceProvider);
    if (_dismissed || persistence.isTipDismissed(widget.tipKey)) {
      return const SizedBox.shrink();
    }

    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.lightbulb_outline, size: 16, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(widget.message, style: Theme.of(context).textTheme.bodySmall),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: () async {
              await persistence.dismissTip(widget.tipKey);
              if (mounted) setState(() => _dismissed = true);
            },
          ),
        ],
      ),
    );
  }
}
