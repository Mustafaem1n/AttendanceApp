import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/attendance_bar.dart';
import '../../shared/layout.dart';
import '../../shared/schedule/format.dart';
import '../absence/models.dart';
import '../attendance/models.dart';
import '../auth/auth_controller.dart';
import '../courses/models.dart';
import '../courses/terms_repository.dart';
import '../teacher/courses_repository.dart';
import '../teacher/device_requests_repository.dart';
import 'dashboard_repository.dart';

/// Web paneli (geniş ekran) giriş sayfası: öğretmen ve super admin.
/// Telefonda bunun yerine sade ana sayfa gösterilir (TeacherHomeScreen / SuperAdminHomeScreen).
class StaffDashboard extends ConsumerWidget {
  const StaffDashboard({super.key, this.superAdmin = false});

  final bool superAdmin;

  Future<void> _refresh(WidgetRef ref) async {
    ref
      ..invalidate(teacherDashboardProvider)
      ..invalidate(teacherScheduleProvider)
      ..invalidate(pendingDeviceRequestCountProvider)
      ..invalidate(activeTermProvider);
    if (superAdmin) ref.invalidate(systemStatsProvider);
    await ref.read(teacherDashboardProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).value;
    final term = ref.watch(activeTermProvider);

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user == null ? l10n.appTitle : l10n.homeWelcome(user.firstName),
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (user != null) l10n.roleName(user.role),
                  term.value?.name ?? (term.hasValue ? l10n.termNone : null),
                ].nonNulls.join(' · '),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: l10n.retry,
          onPressed: () => _refresh(ref),
          icon: const Icon(Icons.refresh),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: () => context.push('/teacher/attendance'),
          icon: const Icon(Icons.qr_code_2_rounded),
          label: Text(l10n.takeAttendance),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
        ),
      ],
    );

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => _refresh(ref),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  const SizedBox(height: 24),
                  if (superAdmin) ...[const _SystemStatsRow(), const SizedBox(height: 16)],
                  if (term.hasValue && term.value == null)
                    _NoTermCard(superAdmin: superAdmin)
                  else
                    const _TeacherPanels(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoTermCard extends StatelessWidget {
  const _NoTermCard({required this.superAdmin});

  final bool superAdmin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: EmptyState(
        icon: Icons.event_busy_outlined,
        message: l10n.termNone,
        hint: superAdmin ? l10n.termNoneHint : l10n.termNoneHintTeacher,
        action: superAdmin
            ? EmptyState.button(
                icon: Icons.add,
                label: l10n.createTerm,
                onPressed: () => context.go('/super/terms'),
              )
            : null,
      ),
    );
  }
}

// --- Super admin: sistem özeti ----------------------------------------------------------

class _SystemStatsRow extends ConsumerWidget {
  const _SystemStatsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final stats = ref.watch(systemStatsProvider);
    return PanelCard(
      title: l10n.systemOverview,
      icon: Icons.insights_outlined,
      child: AsyncView(
        value: stats,
        onRetry: () => ref.invalidate(systemStatsProvider),
        skeleton: const Skeleton(child: SkeletonBox(height: 72, radius: 12)),
        data: (s) => Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _StatTile(
              icon: Icons.co_present_outlined,
              label: l10n.statsTeachers,
              value: '${s.teachers}',
              onTap: () => context.go('/super/teachers'),
            ),
            _StatTile(
              icon: Icons.school_outlined,
              label: l10n.statsStudents,
              value: '${s.students}',
              onTap: () => context.go('/super/users'),
            ),
            _StatTile(
              icon: Icons.menu_book_outlined,
              label: l10n.statsCourses,
              value: '${s.courses}',
            ),
            _StatTile(
              icon: Icons.today_outlined,
              label: l10n.statsSessionsToday,
              value: '${s.sessionsToday}',
            ),
            _StatTile(
              icon: Icons.sensors,
              label: l10n.statsOpenSessions,
              value: '${s.openSessions}',
              highlight: s.openSessions > 0,
            ),
            _StatTile(
              icon: Icons.phonelink_setup_outlined,
              label: l10n.statsPendingRequests,
              value: '${s.pendingRequests}',
              highlight: s.pendingRequests > 0,
              onTap: () => context.go('/teacher/requests'),
            ),
            _StatTile(
              icon: Icons.block,
              label: l10n.statsDisabled,
              value: '${s.disabledAccounts}',
              onTap: () => context.go('/super/users'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: 160,
      child: Material(
        color: highlight ? scheme.primaryContainer : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: scheme.primary),
                const SizedBox(height: 8),
                Text(value, style: theme.textTheme.headlineSmall),
                Text(label, style: theme.textTheme.bodySmall, maxLines: 1),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- Öğretmen bölümleri ----------------------------------------------------------------

class _TeacherPanels extends ConsumerWidget {
  const _TeacherPanels();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(teacherDashboardProvider);
    return AsyncView(
      value: dashboard,
      onRetry: () => ref.invalidate(teacherDashboardProvider),
      skeleton: const Skeleton(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: SkeletonBox(height: 320, radius: 12)),
            SizedBox(width: 16),
            Expanded(flex: 2, child: SkeletonBox(height: 320, radius: 12)),
          ],
        ),
      ),
      data: (d) => LayoutBuilder(
        builder: (context, constraints) {
          final left = [
            if (d.openSessions.isNotEmpty) _OpenSessionsCard(d.openSessions),
            const _TodayCard(),
            _RecentSessionsCard(d.recentSessions),
          ];
          final right = [_AtRiskCard(d.atRisk), const _RequestsCard()];
          Widget column(List<Widget> cards) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, c) in cards.indexed) ...[if (i > 0) const SizedBox(height: 16), c],
            ],
          );
          if (constraints.maxWidth < 760) return column([...left, ...right]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: column(left)),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: column(right)),
            ],
          );
        },
      ),
    );
  }
}

class _OpenSessionsCard extends StatelessWidget {
  const _OpenSessionsCard(this.sessions);

  final List<SessionSummary> sessions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            for (final s in sessions)
              ListTile(
                leading: Icon(Icons.sensors, color: scheme.onPrimaryContainer),
                title: Text(
                  '${l10n.dashboardOpenSessions}: ${s.courseCode} – '
                  '${sectionLabel(l10n, s.sectionName)}',
                ),
                subtitle: Text(l10n.presentOf(s.presentCount, s.totalCount)),
                trailing: FilledButton(
                  onPressed: () => context.push('/teacher/sessions/${s.id}'),
                  child: Text(l10n.openSessionExists),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TodayCard extends ConsumerWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final schedule = ref.watch(teacherScheduleProvider);
    final now = ref.watch(clockProvider)();
    final minutes = now.hour * 60 + now.minute;
    int toMin(TimeOfDay t) => t.hour * 60 + t.minute;

    return PanelCard(
      title: l10n.dashboardToday,
      icon: Icons.today_outlined,
      padding: const EdgeInsets.only(bottom: 8),
      child: AsyncView<List<ScheduleEntry>>(
        value: schedule,
        onRetry: () => ref.invalidate(teacherScheduleProvider),
        skeleton: const SkeletonList(items: 2, padding: EdgeInsets.symmetric(horizontal: 16)),
        data: (entries) {
          final today = entries.where((e) => e.slot.weekday == todayWeekday(now)).toList()
            ..sort((a, b) => toMin(a.slot.start).compareTo(toMin(b.slot.start)));
          if (today.isEmpty) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(l10n.dashboardNoClassesToday),
            );
          }
          final nextIndex = today.indexWhere((e) => toMin(e.slot.start) > minutes);
          return Column(
            children: [
              for (final (i, e) in today.indexed)
                Builder(
                  builder: (context) {
                    final current = toMin(e.slot.start) <= minutes && minutes < toMin(e.slot.end);
                    final done = minutes >= toMin(e.slot.end);
                    final badge = current
                        ? l10n.dashboardNow
                        : done
                        ? l10n.dashboardDone
                        : i == nextIndex
                        ? l10n.dashboardNext
                        : null;
                    return ListTile(
                      enabled: !done,
                      leading: Container(
                        width: 6,
                        height: 40,
                        decoration: BoxDecoration(
                          color: courseColor(context, e.courseId),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      title: Text('${e.courseCode} · ${e.courseName}'),
                      subtitle: Text(
                        [
                          timeRange(e.slot),
                          sectionLabel(l10n, e.sectionName),
                          e.classroom,
                        ].nonNulls.join(' · '),
                      ),
                      trailing: current
                          ? FilledButton.tonal(
                              onPressed: () => context.push('/teacher/attendance'),
                              child: Text(l10n.takeAttendance),
                            )
                          : badge == null
                          ? null
                          : Text(badge, style: theme.textTheme.labelMedium),
                      onTap: () => context.go('/teacher/courses/${e.courseId}'),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _RecentSessionsCard extends StatelessWidget {
  const _RecentSessionsCard(this.sessions);

  final List<SessionSummary> sessions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final date = DateFormat.MMMd(l10n.localeName);
    if (sessions.isEmpty) {
      return PanelCard(
        title: l10n.dashboardRecent,
        icon: Icons.bar_chart_outlined,
        child: Text(l10n.dashboardNoRecent),
      );
    }
    // Grafikte eskiden yeniye
    final chronological = sessions.reversed.toList();
    double rate(SessionSummary s) => s.totalCount == 0 ? 0 : s.presentCount * 100 / s.totalCount;
    return PanelCard(
      title: l10n.dashboardRecent,
      icon: Icons.bar_chart_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.dashboardParticipation, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          SizedBox(
            height: 160,
            child: BarChart(
              BarChartData(
                maxY: 100,
                minY: 0,
                gridData: const FlGridData(drawVerticalLine: false, horizontalInterval: 25),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, _, rod, _) {
                      final s = chronological[group.x];
                      return BarTooltipItem(
                        '${s.courseCode}\n${l10n.presentOf(s.presentCount, s.totalCount)}',
                        TextStyle(color: theme.colorScheme.onInverseSurface),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 36,
                      interval: 50,
                      getTitlesWidget: (v, _) =>
                          Text('%${v.toInt()}', style: theme.textTheme.labelSmall),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      getTitlesWidget: (v, _) {
                        final s = chronological[v.toInt()];
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${s.courseCode}\n${date.format(s.startedAt.toLocal())}',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (final (i, s) in chronological.indexed)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: rate(s),
                          width: 18,
                          color: theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final s in sessions.take(5))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${s.courseCode} – ${sectionLabel(l10n, s.sectionName)}'),
              subtitle: Text(
                DateFormat.yMMMd(l10n.localeName).add_Hm().format(s.startedAt.toLocal()),
              ),
              trailing: Text(l10n.presentOf(s.presentCount, s.totalCount)),
              onTap: s.courseId == null
                  ? null
                  : () => context.go(
                      '/teacher/courses/${s.courseId}/sections/${s.sectionId}/sessions/${s.id}',
                    ),
            ),
        ],
      ),
    );
  }
}

class _AtRiskCard extends StatelessWidget {
  const _AtRiskCard(this.students);

  final List<AtRiskStudent> students;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PanelCard(
      title: l10n.dashboardAtRisk,
      icon: Icons.warning_amber_rounded,
      padding: const EdgeInsets.only(bottom: 8),
      child: students.isEmpty
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l10n.dashboardNoAtRisk)),
                ],
              ),
            )
          : Column(
              children: [
                for (final s in students.take(12))
                  ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: _levelColor(theme, s.summary.level),
                      child: Text(
                        '${s.summary.absent}',
                        style: TextStyle(color: theme.colorScheme.onError),
                      ),
                    ),
                    title: Text(s.fullName),
                    subtitle: Text(
                      '${s.courseCode} · ${sectionLabel(l10n, s.sectionName)} · '
                      '${remainingText(l10n, s.summary)}',
                    ),
                    onTap: () => context.push('/teacher/students/${s.studentId}'),
                  ),
                if (students.length > 12)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('+${students.length - 12}', style: theme.textTheme.bodySmall),
                  ),
              ],
            ),
    );
  }

  static Color _levelColor(ThemeData theme, AbsenceLevel? level) => switch (level) {
    AbsenceLevel.red => theme.colorScheme.error,
    AbsenceLevel.yellow => const Color(0xFFE0A100),
    _ => theme.colorScheme.outline,
  };
}

class _RequestsCard extends ConsumerWidget {
  const _RequestsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final pending = ref.watch(pendingDeviceRequestCountProvider).value ?? 0;
    return PanelCard(
      title: l10n.requestsTitle,
      icon: Icons.phonelink_setup_outlined,
      action: TextButton(
        onPressed: () => context.go('/teacher/requests'),
        child: Text(l10n.viewAll),
      ),
      child: Text(
        pending == 0 ? l10n.deviceRequestsEmpty : '$pending ${l10n.statsPendingRequests}',
        style: pending == 0
            ? null
            : theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary),
      ),
    );
  }
}
