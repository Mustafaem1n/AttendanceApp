import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../accounts/reset_password.dart';
import '../../shared/async_view.dart';
import '../../shared/attendance_bar.dart';
import '../../shared/schedule/format.dart';
import '../attendance/attendance_repository.dart';
import '../attendance/models.dart';
import 'courses_repository.dart';

/// Şube detayı: öğrenciler + devamsızlık barları, oturum geçmişi + katılım grafiği (FR-43).
class SectionDetailScreen extends ConsumerWidget {
  const SectionDetailScreen({super.key, required this.courseId, required this.sectionId});

  final int courseId;
  final int sectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final course = ref.watch(courseProvider(courseId)).value;
    final section = course?.sections.where((s) => s.id == sectionId).firstOrNull;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            course == null ? '' : '${course.code} · ${sectionLabel(l10n, section?.name)}',
          ),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.students),
              Tab(text: l10n.tabSessions),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _StudentsTab(sectionId: sectionId),
            _SessionsTab(courseId: courseId, sectionId: sectionId),
          ],
        ),
      ),
    );
  }
}

class _StudentsTab extends ConsumerWidget {
  const _StudentsTab({required this.sectionId});

  final int sectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final students = ref.watch(sectionStudentsProvider(sectionId));
    return RefreshIndicator(
      onRefresh: () => ref.refresh(sectionStudentsProvider(sectionId).future),
      child: AsyncView(
        value: students,
        onRetry: () => ref.invalidate(sectionStudentsProvider(sectionId)),
        data: (list) => list.isEmpty
            ? ListView(
                children: [EmptyState(icon: Icons.people_outline, message: l10n.noStudents)],
              )
            : ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final s = list[i];
                  return ListTile(
                    leading: CircleAvatar(child: Text(s.firstName.characters.first)),
                    title: Text(s.fullName),
                    trailing: PopupMenuButton<void>(
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          onTap: () => resetPasswordFlow(
                            context,
                            ref,
                            userId: s.studentId,
                            name: s.fullName,
                          ),
                          child: ListTile(
                            leading: const Icon(Icons.key_outlined),
                            title: Text(l10n.resetPassword),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text([s.studentNo, s.email].nonNulls.join(' · ')),
                        const SizedBox(height: 6),
                        AttendanceBar(summary: s.attendance),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _SessionsTab extends ConsumerWidget {
  const _SessionsTab({required this.courseId, required this.sectionId});

  final int courseId;
  final int sectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final format = DateFormat.yMMMEd(l10n.localeName).add_Hm();
    final sessions = ref.watch(sectionSessionsProvider(sectionId));
    return RefreshIndicator(
      onRefresh: () => ref.refresh(sectionSessionsProvider(sectionId).future),
      child: AsyncView(
        value: sessions,
        onRetry: () => ref.invalidate(sectionSessionsProvider(sectionId)),
        data: (list) {
          if (list.isEmpty) {
            return ListView(
              children: [EmptyState(icon: Icons.history, message: l10n.noSessionsYet)],
            );
          }
          final closed = list.where((s) => !s.isOpen).toList().reversed.toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (closed.isNotEmpty) ...[
                Text(l10n.participationRate, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                SizedBox(height: 180, child: ParticipationChart(sessions: closed)),
                const SizedBox(height: 16),
              ],
              for (final s in list)
                Card.outlined(
                  child: ListTile(
                    title: Text(format.format(s.startedAt.toLocal())),
                    subtitle: Text(l10n.presentOf(s.presentCount, s.totalCount)),
                    trailing: s.isOpen
                        ? Chip(label: Text(l10n.sessionOpenBadge))
                        : const Icon(Icons.chevron_right),
                    onTap: () => context.push(
                      s.isOpen
                          ? '/teacher/sessions/${s.id}'
                          : '/teacher/courses/$courseId/sections/$sectionId/sessions/${s.id}',
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Oturum bazlı katılım oranı (eskiden yeniye; son 20 oturum).
class ParticipationChart extends StatelessWidget {
  const ParticipationChart({super.key, required this.sessions});

  final List<SessionSummary> sessions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = sessions.length > 20 ? sessions.sublist(sessions.length - 20) : sessions;
    final day = DateFormat.Md(AppLocalizations.of(context).localeName);
    return BarChart(
      BarChartData(
        maxY: 100,
        minY: 0,
        gridData: const FlGridData(drawVerticalLine: false, horizontalInterval: 25),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 25,
              reservedSize: 40,
              getTitlesWidget: (v, _) => Text('%${v.toInt()}', style: theme.textTheme.labelSmall),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                // Kalabalık olmasın: en fazla ~6 etiket
                final step = (shown.length / 6).ceil().clamp(1, 20);
                if (i % step != 0 || i >= shown.length) return const SizedBox.shrink();
                return Text(
                  day.format(shown[i].startedAt.toLocal()),
                  style: theme.textTheme.labelSmall,
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < shown.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: shown[i].totalCount == 0
                      ? 0
                      : shown[i].presentCount * 100 / shown[i].totalCount,
                  color: theme.colorScheme.primary,
                  width: 14,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
