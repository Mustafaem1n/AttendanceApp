import 'package:flutter/material.dart';

import '../features/absence/models.dart';
import '../l10n/app_localizations.dart';

/// FR-81 renkleri; açık ve koyu temada okunur.
Color levelColor(BuildContext context, AbsenceLevel level) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return switch (level) {
    AbsenceLevel.green => dark ? const Color(0xFF66BB6A) : const Color(0xFF2E7D32),
    AbsenceLevel.yellow => dark ? const Color(0xFFFFCA28) : const Color(0xFFE6A100),
    AbsenceLevel.red => dark ? const Color(0xFFEF5350) : const Color(0xFFC62828),
  };
}

String remainingText(AppLocalizations l10n, AbsenceSummary s) => switch (s.remaining) {
  null => l10n.noAbsenceLimit,
  final r when r < 0 => l10n.overLimit(-r),
  final r => l10n.remainingRights(r),
};

/// Devamsızlık barı: dolu kısım = kullanılan hak (yeşil < %50 ≤ sarı < %100 ≤ kırmızı).
/// Derste devamsızlık hakkı tanımlı değilse bar yerine yalnızca sayılar gösterilir.
class AttendanceBar extends StatelessWidget {
  const AttendanceBar({super.key, required this.summary, this.showLabels = true});

  final AbsenceSummary summary;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final limit = summary.absenceLimit;
    if (limit == null) {
      return Text(
        l10n.absenceCountOnly(summary.absent, summary.heldSessions),
        style: theme.textTheme.bodySmall,
      );
    }
    final color = levelColor(context, summary.level!);
    final bar = Semantics(
      label:
          '${l10n.absenceUsage(summary.absent, limit)}, '
          '${remainingText(l10n, summary)}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: summary.usage,
          minHeight: 10,
          color: color,
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
        ),
      ),
    );
    if (!showLabels) return bar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        bar,
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.absenceUsage(summary.absent, limit),
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(width: 8),
            // Dar ekranda uzun metin ("Devamsızlık hakkın kalmadı") satırı taşırmasın
            Flexible(
              child: Text(
                remainingText(l10n, summary),
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Tablo hücresi için tek satırlık bar: renk + "kalan hak" metni (satır yüksekliğine sığar).
class CompactAttendanceBar extends StatelessWidget {
  const CompactAttendanceBar({super.key, required this.summary});

  final AbsenceSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final limit = summary.absenceLimit;
    if (limit == null || summary.level == null) {
      return Text(l10n.noAbsenceLimit, style: theme.textTheme.bodySmall);
    }
    final color = levelColor(context, summary.level!);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 64,
          child: LinearProgressIndicator(
            value: summary.usage,
            minHeight: 6,
            color: color,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: remainingText(l10n, summary),
          child: Text('${summary.absent}/$limit', style: TextStyle(color: color)),
        ),
      ],
    );
  }
}
