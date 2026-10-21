import 'package:flutter/material.dart';

import '../../features/courses/models.dart';
import '../../l10n/app_localizations.dart';
import 'format.dart';

/// Geniş ekranda haftalık ızgara, telefonda gün sekmeli liste (FR-42).
class ScheduleView extends StatelessWidget {
  const ScheduleView({super.key, required this.entries, this.onTap, this.showTeacher = false});

  static const wideBreakpoint = 720.0;

  final List<ScheduleEntry> entries;
  final ValueChanged<ScheduleEntry>? onTap;
  final bool showTeacher;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth >= wideBreakpoint
          ? ScheduleGrid(entries: entries, onTap: onTap)
          : DayList(entries: entries, onTap: onTap, showTeacher: showTeacher),
    );
  }
}

/// Hafta sonu yalnızca o günlerde ders varsa gösterilir.
List<int> visibleWeekdays(List<ScheduleEntry> entries) {
  final hasSat = entries.any((e) => e.slot.weekday == 5);
  final hasSun = entries.any((e) => e.slot.weekday == 6);
  return [0, 1, 2, 3, 4, if (hasSat || hasSun) 5, if (hasSun) 6];
}

class DayList extends StatelessWidget {
  const DayList({
    super.key,
    required this.entries,
    this.onTap,
    this.showTeacher = false,
    this.today,
  });

  final List<ScheduleEntry> entries;
  final ValueChanged<ScheduleEntry>? onTap;
  final bool showTeacher;

  /// Testler için; varsayılan bugündür.
  final int? today;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final days = visibleWeekdays(entries);
    final todayIndex = days.indexOf(today ?? todayWeekday());
    return DefaultTabController(
      length: days.length,
      initialIndex: todayIndex < 0 ? 0 : todayIndex,
      child: Column(
        children: [
          TabBar(
            isScrollable: days.length > 5,
            tabAlignment: days.length > 5 ? TabAlignment.start : TabAlignment.fill,
            tabs: [for (final d in days) Tab(text: weekdayName(l10n, d, short: true))],
          ),
          Expanded(
            child: TabBarView(
              children: [
                for (final d in days)
                  _DayEntries(
                    entries: entries.where((e) => e.slot.weekday == d).toList(),
                    onTap: onTap,
                    showTeacher: showTeacher,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayEntries extends StatelessWidget {
  const _DayEntries({
    required this.entries,
    required this.onTap,
    required this.showTeacher,
    this.embedded = false,
  });

  final List<ScheduleEntry> entries;
  final ValueChanged<ScheduleEntry>? onTap;
  final bool showTeacher;

  /// Haftalık listenin içinde: kendi kaydırması ve kenar boşluğu olmaz.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (entries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_available_outlined, size: 48, color: theme.colorScheme.outline),
            const SizedBox(height: 8),
            Text(l10n.scheduleEmptyDay, style: theme.textTheme.bodyLarge),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: embedded ? EdgeInsets.zero : const EdgeInsets.all(16),
      shrinkWrap: embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final e = entries[i];
        final details = [
          sectionLabel(l10n, e.sectionName),
          ?e.classroom,
          if (showTeacher) e.teacherName,
        ].join(' · ');
        return Card.filled(
          color: courseColor(context, e.courseId),
          margin: EdgeInsets.zero,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap == null ? null : () => onTap!(e),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(formatTime(e.slot.start), style: theme.textTheme.titleMedium),
                        Text(formatTime(e.slot.end), style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${e.courseCode} · ${e.courseName}',
                          style: theme.textTheme.titleMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(details, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ScheduleGrid extends StatelessWidget {
  const ScheduleGrid({super.key, required this.entries, this.onTap});

  static const hourHeight = 56.0;
  static const timeColumnWidth = 52.0;

  final List<ScheduleEntry> entries;
  final ValueChanged<ScheduleEntry>? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final days = visibleWeekdays(entries);

    var firstHour = 8, lastHour = 18;
    for (final e in entries) {
      firstHour = firstHour < e.slot.start.hour ? firstHour : e.slot.start.hour;
      final endHour = e.slot.end.minute > 0 ? e.slot.end.hour + 1 : e.slot.end.hour;
      lastHour = lastHour > endHour ? lastHour : endHour;
    }
    final hours = lastHour - firstHour;
    final today = todayWeekday();

    return Column(
      children: [
        Row(
          children: [
            const SizedBox(width: timeColumnWidth),
            for (final d in days)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    weekdayName(l10n, d),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: d == today ? theme.colorScheme.primary : null,
                      fontWeight: d == today ? FontWeight.bold : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            child: SizedBox(
              height: hours * hourHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: timeColumnWidth,
                    child: Stack(
                      children: [
                        for (var h = 0; h < hours; h++)
                          Positioned(
                            top: h * hourHeight + 2,
                            right: 8,
                            child: Text(
                              '${(firstHour + h).toString().padLeft(2, '0')}:00',
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (final d in days)
                    Expanded(
                      child: _DayColumn(
                        entries: entries.where((e) => e.slot.weekday == d).toList(),
                        firstHour: firstHour,
                        hours: hours,
                        onTap: onTap,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.entries,
    required this.firstHour,
    required this.hours,
    required this.onTap,
  });

  final List<ScheduleEntry> entries;
  final int firstHour;
  final int hours;
  final ValueChanged<ScheduleEntry>? onTap;

  /// Çakışan dersler yan yana şeritlere yerleşir (öğrencinin iki dersi çakışabilir).
  List<int> _lanes(List<ScheduleEntry> sorted) {
    final laneEnds = <int>[];
    return [
      for (final e in sorted)
        () {
          final start = minutesOf(e.slot.start);
          var lane = laneEnds.indexWhere((end) => end <= start);
          if (lane < 0) {
            laneEnds.add(0);
            lane = laneEnds.length - 1;
          }
          laneEnds[lane] = minutesOf(e.slot.end);
          return lane;
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sorted = [...entries]
      ..sort((a, b) => minutesOf(a.slot.start).compareTo(minutesOf(b.slot.start)));
    final lanes = _lanes(sorted);
    final laneCount = lanes.isEmpty ? 1 : lanes.reduce((a, b) => a > b ? a : b) + 1;
    const h = ScheduleGrid.hourHeight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final laneWidth = constraints.maxWidth / laneCount;
        return Stack(
          children: [
            for (var i = 0; i < hours; i++)
              Positioned(
                top: i * h,
                left: 0,
                right: 0,
                child: Divider(height: 1, color: theme.colorScheme.outlineVariant),
              ),
            for (var i = 0; i < sorted.length; i++)
              Positioned(
                top: (minutesOf(sorted[i].slot.start) - firstHour * 60) / 60 * h,
                height: (minutesOf(sorted[i].slot.end) - minutesOf(sorted[i].slot.start)) / 60 * h,
                left: lanes[i] * laneWidth + 2,
                width: laneWidth - 4,
                child: _GridBlock(entry: sorted[i], onTap: onTap),
              ),
          ],
        );
      },
    );
  }
}

class _GridBlock extends StatelessWidget {
  const _GridBlock({required this.entry, required this.onTap});

  final ScheduleEntry entry;
  final ValueChanged<ScheduleEntry>? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final e = entry;
    return Material(
      color: courseColor(context, e.courseId),
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null ? null : () => onTap!(e),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                e.courseCode,
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Flexible(
                child: Text(
                  [timeRange(e.slot), sectionLabel(l10n, e.sectionName), ?e.classroom].join('\n'),
                  style: theme.textTheme.labelSmall,
                  overflow: TextOverflow.fade,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Haftanın tamamı tek seferde: geniş ekranda ızgara, telefonda gün başlıklı tek liste.
class WeekScheduleView extends StatelessWidget {
  const WeekScheduleView({
    super.key,
    required this.entries,
    this.onTap,
    this.showTeacher = false,
    this.today,
  });

  final List<ScheduleEntry> entries;
  final ValueChanged<ScheduleEntry>? onTap;
  final bool showTeacher;

  /// Testler için; varsayılan bugündür.
  final int? today;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth >= ScheduleView.wideBreakpoint
          ? ScheduleGrid(entries: entries, onTap: onTap)
          : WeekList(entries: entries, onTap: onTap, showTeacher: showTeacher, today: today),
    );
  }
}

class WeekList extends StatelessWidget {
  const WeekList({
    super.key,
    required this.entries,
    this.onTap,
    this.showTeacher = false,
    this.today,
  });

  final List<ScheduleEntry> entries;
  final ValueChanged<ScheduleEntry>? onTap;
  final bool showTeacher;
  final int? today;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final todayIndex = today ?? todayWeekday();
    final days = [
      for (final d in visibleWeekdays(entries))
        if (entries.any((e) => e.slot.weekday == d)) d,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        for (final d in days) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Row(
              children: [
                Text(
                  weekdayName(l10n, d),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: d == todayIndex ? theme.colorScheme.primary : null,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (d == todayIndex) ...[
                  const SizedBox(width: 8),
                  Chip(
                    label: Text(l10n.today),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ],
              ],
            ),
          ),
          _DayEntries(
            entries: entries.where((e) => e.slot.weekday == d).toList(),
            onTap: onTap,
            showTeacher: showTeacher,
            embedded: true,
          ),
        ],
      ],
    );
  }
}
