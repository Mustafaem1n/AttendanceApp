import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/attendance_bar.dart';
import '../../shared/layout.dart';
import '../../shared/schedule/format.dart';
import '../absence/models.dart';
import 'student_repository.dart';

const _green = Color(0xFF16A34A);
const _amber = Color(0xFFE0A100);

/// Devam özeti: genel katılım, dersler (en riskli önce) ve geçmiş oturumların takvimi.
class AttendanceSummaryScreen extends ConsumerWidget {
  const AttendanceSummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final courses = ref.watch(myAttendanceProvider);
    final history = ref.watch(myAttendanceHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.attendanceSummaryTitle)),
      body: RefreshIndicator(
        onRefresh: () {
          ref.invalidate(myAttendanceHistoryProvider);
          return ref.refresh(myAttendanceProvider.future);
        },
        child: AsyncView(
          value: courses,
          onRetry: () => ref.invalidate(myAttendanceProvider),
          data: (list) => list.isEmpty
              ? ListView(
                  children: [
                    EmptyState(
                      icon: Icons.insights_outlined,
                      message: l10n.noCoursesStudent,
                      action: EmptyState.button(
                        icon: Icons.add,
                        label: l10n.addCourse,
                        onPressed: () => context.push('/student/add-course'),
                      ),
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ContentWidth(
                      maxWidth: 720,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _OverallCard(courses: list),
                          const SizedBox(height: 16),
                          for (final c in _byRisk(list)) ...[
                            _CourseRow(course: c),
                            const SizedBox(height: 8),
                          ],
                          const SizedBox(height: 8),
                          AsyncView(
                            value: history,
                            onRetry: () => ref.invalidate(myAttendanceHistoryProvider),
                            skeleton: const Skeleton(child: SkeletonBox(height: 320, radius: 16)),
                            data: (items) => _CalendarCard(items: items),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// En az hakkı kalan önce; sınırı olmayanlar sonda (katılıma göre).
  static List<MyCourseAttendance> _byRisk(List<MyCourseAttendance> list) => [...list]
    ..sort((a, b) {
      final ra = a.summary.remaining, rb = b.summary.remaining;
      if (ra != null && rb != null) return ra.compareTo(rb);
      if (ra != null) return -1;
      if (rb != null) return 1;
      return b.summary.absent.compareTo(a.summary.absent);
    });
}

int _percent(int present, int held) => held == 0 ? 100 : (present * 100 / held).round();

class _OverallCard extends StatelessWidget {
  const _OverallCard({required this.courses});

  final List<MyCourseAttendance> courses;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final present = courses.fold(0, (s, c) => s + c.summary.present);
    final absent = courses.fold(0, (s, c) => s + c.summary.absent);
    final held = present + absent;
    final pct = _percent(present, held);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 88,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: held == 0 ? 0 : present / held,
                    strokeWidth: 9,
                    strokeCap: StrokeCap.round,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                  Center(child: Text('%$pct', style: theme.textTheme.titleLarge)),
                ],
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.overallAttendance, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(l10n.sessionsCount(held), style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 16,
                    children: [
                      _Legend(color: _green, label: '${l10n.statPresent}: $present'),
                      _Legend(color: theme.colorScheme.error, label: '${l10n.statAbsent}: $absent'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.course});

  final MyCourseAttendance course;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = course.summary;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/student/courses/${course.courseId}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${course.courseCode} · ${course.courseName}',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    '%${_percent(s.present, s.heldSessions)}',
                    style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              AttendanceBar(summary: s),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aylık takvim: her gün o günün oturumlarına göre renklenir (tümü geldi / karışık / gelmedi).
class _CalendarCard extends ConsumerStatefulWidget {
  const _CalendarCard({required this.items});

  final List<AttendanceHistoryItem> items;

  @override
  ConsumerState<_CalendarCard> createState() => _CalendarCardState();
}

class _CalendarCardState extends ConsumerState<_CalendarCard> {
  late DateTime _month = () {
    final now = ref.read(clockProvider)();
    return DateTime(now.year, now.month);
  }();

  Map<DateTime, List<AttendanceHistoryItem>> get _byDay {
    final map = <DateTime, List<AttendanceHistoryItem>>{};
    for (final i in widget.items) {
      final d = i.startedAt;
      map.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(i);
    }
    return map;
  }

  void _showDay(DateTime day, List<AttendanceHistoryItem> sessions) {
    final l10n = AppLocalizations.of(context);
    final time = DateFormat.Hm(l10n.localeName);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                DateFormat.yMMMMEEEEd(l10n.localeName).format(day),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final s in sessions)
              ListTile(
                leading: Icon(
                  s.present ? Icons.check_circle : Icons.cancel,
                  color: s.present ? _green : Theme.of(context).colorScheme.error,
                ),
                title: Text('${s.courseCode} · ${s.courseName}'),
                subtitle: Text(
                  [
                    time.format(s.startedAt),
                    s.present ? l10n.statPresent : l10n.statAbsent,
                    if (s.manual) l10n.manualBadge,
                  ].join(' · '),
                ),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/student/courses/${s.courseId}');
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final byDay = _byDay;
    final first = DateTime(_month.year, _month.month);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leading = first.weekday - 1; // Pazartesi başlar
    final today = ref.watch(clockProvider)();

    Color? colorOf(List<AttendanceHistoryItem>? sessions) {
      if (sessions == null || sessions.isEmpty) return null;
      final present = sessions.where((s) => s.present).length;
      if (present == sessions.length) return _green;
      if (present == 0) return theme.colorScheme.error;
      return _amber;
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.calendarTitle,
                    style: theme.textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: MaterialLocalizations.of(context).previousMonthTooltip,
                  onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(DateFormat.yMMMM(l10n.localeName).format(_month)),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: MaterialLocalizations.of(context).nextMonthTooltip,
                  onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (var d = 0; d < 7; d++)
                  Expanded(
                    child: Center(
                      child: Text(
                        weekdayName(l10n, d, short: true),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.1,
              children: [
                for (var i = 0; i < leading; i++) const SizedBox.shrink(),
                for (var day = 1; day <= daysInMonth; day++)
                  Builder(
                    builder: (context) {
                      final date = DateTime(_month.year, _month.month, day);
                      final sessions = byDay[date];
                      final color = colorOf(sessions);
                      final isToday =
                          date.year == today.year &&
                          date.month == today.month &&
                          date.day == today.day;
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: sessions == null ? null : () => _showDay(date, sessions),
                        child: Container(
                          margin: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: color?.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: isToday
                                ? Border.all(color: theme.colorScheme.primary, width: 1.5)
                                : null,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('$day', style: theme.textTheme.bodySmall),
                              if (color != null)
                                Container(
                                  margin: const EdgeInsets.only(top: 2),
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _Legend(color: _green, label: l10n.statPresent),
                _Legend(color: _amber, label: l10n.calendarMixed),
                _Legend(color: theme.colorScheme.error, label: l10n.statAbsent),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
