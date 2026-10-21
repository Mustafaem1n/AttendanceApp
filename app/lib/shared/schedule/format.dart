import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../features/courses/models.dart';
import '../../l10n/app_localizations.dart';

/// 1 Ocak 2024 Pazartesi'dir → weekday 0 = Pazartesi.
DateTime _dayOf(int weekday) => DateTime(2024, 1, 1 + weekday);

String weekdayName(AppLocalizations l10n, int weekday, {bool short = false}) =>
    (short ? DateFormat.E(l10n.localeName) : DateFormat.EEEE(l10n.localeName)).format(
      _dayOf(weekday),
    );

String timeRange(Slot slot) => '${formatTime(slot.start)}–${formatTime(slot.end)}';

String slotText(AppLocalizations l10n, Slot slot) =>
    '${weekdayName(l10n, slot.weekday)} ${timeRange(slot)}';

String sectionLabel(AppLocalizations l10n, String? name) =>
    name == null ? l10n.noSection : l10n.sectionName(name);

/// Bugünün weekday değeri (0 = Pazartesi).
int todayWeekday([DateTime? now]) => (now ?? DateTime.now()).weekday - 1;

/// Ders koduna göre sabit, açık/koyu temada okunur renk.
Color courseColor(BuildContext context, int courseId) {
  const hues = [220.0, 160.0, 30.0, 280.0, 350.0, 190.0, 50.0, 120.0];
  final dark = Theme.of(context).brightness == Brightness.dark;
  return HSLColor.fromAHSL(1, hues[courseId % hues.length], 0.5, dark ? 0.28 : 0.88).toColor();
}
