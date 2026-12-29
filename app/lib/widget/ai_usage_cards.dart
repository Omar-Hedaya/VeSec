import 'dart:async';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/ai_assistant_service.dart';
import 'package:localsend_app/util/mod_strings.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Gemini-style "سقف الاستخدام" (Usage Limits) cards backed by local token tracking
/// in [PersistenceService] (supports custom daily/weekly limits and manual reset).
class AiUsageCards extends StatefulWidget {
  final AiProviderKind providerKind;

  const AiUsageCards({
    required this.providerKind,
    super.key,
  });

  /// Opens the Usage Limits cards in a clean modal bottom sheet from the AI tab.
  static Future<void> showSheet(BuildContext context, AiProviderKind kind) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: AiUsageCards(providerKind: kind),
        ),
      ),
    );
  }

  @override
  State<AiUsageCards> createState() => _AiUsageCardsState();
}

class _AiUsageCardsState extends State<AiUsageCards> with Refena {
  String _formatResetTime(int epochMs, {required bool includeDate}) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs).toLocal();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (!includeDate) {
      return '$hh:$mm';
    }
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} $hh:$mm';
  }

  Future<void> _editLimits() async {
    final p = ref.read(persistenceProvider);
    final dailyCtrl = TextEditingController(text: p.getAiDailyTokenLimit().toString());
    final weeklyCtrl = TextEditingController(text: p.getAiWeeklyTokenLimit().toString());

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(ModStrings.aiUsageConfigure),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(ModStrings.aiDailyLimitLabel, style: Theme.of(dialogCtx).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: dailyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(ModStrings.aiWeeklyLimitLabel, style: Theme.of(dialogCtx).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: weeklyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: Text(t.general.cancel)),
          FilledButton(onPressed: () => Navigator.of(dialogCtx).pop(true), child: Text(ModStrings.accept)),
        ],
      ),
    );

    if (saved == true) {
      final d = int.tryParse(dailyCtrl.text.trim());
      final w = int.tryParse(weeklyCtrl.text.trim());
      if (d != null && d > 0) await p.setAiDailyTokenLimit(d);
      if (w != null && w > 0) await p.setAiWeeklyTokenLimit(w);
      if (mounted) setState(() {});
    }
    dailyCtrl.dispose();
    weeklyCtrl.dispose();
  }

  Widget _buildQuotaTile(
    BuildContext context, {
    required String title,
    required int used,
    required int limit,
    required String resetLabel,
  }) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final safeLimit = limit > 0 ? limit : 1;
    final ratio = (used / safeLimit).clamp(0.0, 1.0);
    final pct = (ratio * 100).round();
    final barColor = ratio >= 0.9 ? Colors.redAccent : (ratio >= 0.7 ? Colors.amber : colors.primary);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E1116) : colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : colors.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                ModStrings.aiUsagePercent(pct),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: barColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 7,
              backgroundColor: isDark ? Colors.white.withValues(alpha: 0.08) : colors.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            ModStrings.aiUsageResetsAt(resetLabel),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant, fontSize: 11),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = ref.read(persistenceProvider);

    if (widget.providerKind == AiProviderKind.local) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0E1116) : colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: colors.primary.withValues(alpha: 0.30),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.all_inclusive_rounded, color: colors.primary, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                ModStrings.aiUsageLocalUnlimited,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    final stats = p.getAiUsageStats();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.data_usage_rounded, size: 18, color: colors.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                ModStrings.aiUsageTitle,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: () => unawaited(_editLimits()),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Text(ModStrings.aiUsageConfigure),
            ),
            TextButton(
              onPressed: () async {
                await p.resetAiUsageStats();
                if (mounted) setState(() {});
              },
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Text(ModStrings.aiUsageReset),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _buildQuotaTile(
          context,
          title: ModStrings.aiUsageDaily,
          used: stats.dailyUsed,
          limit: stats.dailyLimit,
          resetLabel: _formatResetTime(stats.dailyResetMs, includeDate: false),
        ),
        const SizedBox(height: 8),
        _buildQuotaTile(
          context,
          title: ModStrings.aiUsageWeekly,
          used: stats.weeklyUsed,
          limit: stats.weeklyLimit,
          resetLabel: _formatResetTime(stats.weeklyResetMs, includeDate: true),
        ),
      ],
    );
  }
}
