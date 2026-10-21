import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/attendance_bar.dart';
import '../../shared/schedule/format.dart';
import '../absence/models.dart';
import 'student_repository.dart';

/// Öğrencinin ders detayı: özet, istatistik ve oturum geçmişi (FR-83).
class CourseAttendanceScreen extends ConsumerWidget {
  const CourseAttendanceScreen({super.key, required this.courseId});

  final int courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(myCourseAttendanceProvider(courseId));
    return Scaffold(
      appBar: AppBar(title: Text(detail.value?.course.courseCode ?? '')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myCourseAttendanceProvider(courseId).future),
        child: AsyncView(
          value: detail,
          onRetry: () => ref.invalidate(myCourseAttendanceProvider(courseId)),
          data: (d) => _Body(detail: d),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.detail});

  final MyCourseAttendanceDetail detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = detail.course;
    final s = c.summary;
    final format = DateFormat.yMMMMEEEEd(l10n.localeName).add_Hm();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(c.courseName, style: theme.textTheme.headlineSmall),
        Text('${sectionLabel(l10n, c.sectionName)} · ${c.teacherName}'),
        const SizedBox(height: 16),
        Row(
          children: [
            // Öğretmen yoklama açtıkça artar (kümülatif)
            _Stat(label: l10n.statTotal, value: '${s.heldSessions}'),
            _Stat(label: l10n.statPresent, value: '${s.present}'),
            _Stat(label: l10n.statAbsent, value: '${s.absent}'),
            if (s.remaining case final remaining?)
              _Stat(
                label: l10n.statRemaining,
                value: '${remaining < 0 ? 0 : remaining}',
                color: levelColor(context, s.level!),
              ),
          ],
        ),
        if (s.hasLimit) ...[const SizedBox(height: 16), AttendanceBar(summary: s)],
        const SizedBox(height: 8),
        Text(switch (s.absenceLimit) {
          null => l10n.studentNoLimitInfo,
          final limit => l10n.studentLimitInfo(limit),
        }, style: theme.textTheme.bodySmall),
        if (s.heldSessions > 0) ...[
          const SizedBox(height: 16),
          SizedBox(height: 140, child: _PresencePie(summary: s)),
        ],
        const SizedBox(height: 24),
        Text(l10n.sessionHistory, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (detail.sessions.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(l10n.noSessionsYet),
          ),
        for (final r in detail.sessions)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              r.present ? Icons.check_circle : Icons.cancel,
              color: levelColor(context, r.present ? AbsenceLevel.green : AbsenceLevel.red),
            ),
            title: Text(format.format(r.startedAt.toLocal())),
            subtitle: r.manual ? Text(l10n.manualBadge) : null,
            trailing: Text(r.present ? l10n.statPresent : l10n.statAbsent),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(label, style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _PresencePie extends StatelessWidget {
  const _PresencePie({required this.summary});

  final AbsenceSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final green = levelColor(context, AbsenceLevel.green);
    final red = levelColor(context, AbsenceLevel.red);
    final total = summary.heldSessions;
    String pct(int n) => '%${(n * 100 / total).round()}';
    return Row(
      children: [
        Expanded(
          child: PieChart(
            PieChartData(
              centerSpaceRadius: 32,
              sectionsSpace: 2,
              sections: [
                if (summary.present > 0)
                  PieChartSectionData(
                    value: summary.present.toDouble(),
                    color: green,
                    title: pct(summary.present),
                    radius: 30,
                    titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                if (summary.absent > 0)
                  PieChartSectionData(
                    value: summary.absent.toDouble(),
                    color: red,
                    title: pct(summary.absent),
                    radius: 30,
                    titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
              ],
            ),
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Legend(color: green, label: '${l10n.statPresent}: ${summary.present}'),
            const SizedBox(height: 8),
            _Legend(color: red, label: '${l10n.statAbsent}: ${summary.absent}'),
          ],
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 8),
      Text(label),
    ],
  );
}
