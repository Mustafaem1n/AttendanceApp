import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../accounts/reset_password.dart';
import '../../shared/async_view.dart';
import '../../shared/attendance_bar.dart';
import '../../shared/layout.dart';
import '../absence/models.dart';
import '../courses/models.dart';
import '../../shared/schedule/format.dart';
import '../attendance/attendance_repository.dart';
import '../attendance/models.dart';
import 'courses_repository.dart';
import 'join_qr_dialog.dart';
import 'student_detail_screen.dart';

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
          actions: [
            if (course != null)
              IconButton(
                icon: const Icon(Icons.qr_code_2_rounded),
                tooltip: l10n.joinQrTitle,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => JoinQrDialog(
                    sectionId: sectionId,
                    courseCode: course.code,
                    sectionName: section?.name,
                  ),
                ),
              ),
            IconButton(
              icon: const Icon(Icons.grid_on_outlined),
              tooltip: l10n.attendanceTable,
              onPressed: () => context.push('/teacher/courses/$courseId/matrix?section=$sectionId'),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.students),
              Tab(text: l10n.tabSessions),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _StudentsTab(sectionId: sectionId, courseCode: course?.code),
            _SessionsTab(courseId: courseId, sectionId: sectionId),
          ],
        ),
      ),
    );
  }
}

class _StudentsTab extends ConsumerWidget {
  const _StudentsTab({required this.sectionId, this.courseCode});

  final int sectionId;
  final String? courseCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final students = ref.watch(sectionStudentsProvider(sectionId));
    final wide = isWideLayout(context);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(sectionStudentsProvider(sectionId).future),
      child: AsyncView(
        value: students,
        onRetry: () => ref.invalidate(sectionStudentsProvider(sectionId)),
        data: (list) => list.isEmpty
            ? ListView(
                children: [
                  EmptyState(
                    icon: Icons.people_outline,
                    message: l10n.noStudents,
                    hint: courseCode == null ? null : l10n.noStudentsHint(courseCode!),
                  ),
                ],
              )
            : wide
            ? _StudentsTable(students: list)
            : ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final s = list[i];
                  return ListTile(
                    leading: CircleAvatar(child: Text(s.firstName.characters.first)),
                    onTap: () => openStudent(context, s.studentId),
                    title: Text(s.fullName),
                    trailing: _ResetMenu(student: s),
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

class _ResetMenu extends ConsumerWidget {
  const _ResetMenu({required this.student});

  final SectionStudent student;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<void>(
      itemBuilder: (_) => [
        PopupMenuItem(
          onTap: () =>
              resetPasswordFlow(context, ref, userId: student.studentId, name: student.fullName),
          child: ListTile(leading: const Icon(Icons.key_outlined), title: Text(l10n.resetPassword)),
        ),
      ],
    );
  }
}

/// Geniş ekranda öğrenciler tablosu: arama, "yalnızca riskli" filtresi, sütuna göre sıralama.
class _StudentsTable extends StatefulWidget {
  const _StudentsTable({required this.students});

  final List<SectionStudent> students;

  @override
  State<_StudentsTable> createState() => _StudentsTableState();
}

class _StudentsTableState extends State<_StudentsTable> {
  String _query = '';
  bool _onlyAtRisk = false;
  int _sortColumn = 0;
  bool _ascending = true;

  static bool _atRisk(AbsenceSummary s) => s.absent > 0 && s.remaining != null && s.remaining! <= 1;

  List<SectionStudent> get _rows {
    final q = _query.trim().toLowerCase();
    final rows = widget.students.where((s) {
      if (_onlyAtRisk && !_atRisk(s.attendance)) return false;
      if (q.isEmpty) return true;
      return '${s.fullName} ${s.studentNo ?? ''} ${s.email}'.toLowerCase().contains(q);
    }).toList();
    int compare(SectionStudent a, SectionStudent b) => switch (_sortColumn) {
      1 => (a.studentNo ?? '').compareTo(b.studentNo ?? ''),
      2 => a.attendance.present.compareTo(b.attendance.present),
      3 => a.attendance.absent.compareTo(b.attendance.absent),
      4 => (a.attendance.remaining ?? 1 << 20).compareTo(b.attendance.remaining ?? 1 << 20),
      _ => '${a.lastName} ${a.firstName}'.compareTo('${b.lastName} ${b.firstName}'),
    };
    rows.sort((a, b) => _ascending ? compare(a, b) : compare(b, a));
    return rows;
  }

  void _sort(int column, bool ascending) => setState(() {
    _sortColumn = column;
    _ascending = ascending;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final rows = _rows;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            SizedBox(
              width: 320,
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.studentsSearchHint,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            FilterChip(
              label: Text(l10n.onlyAtRisk),
              avatar: const Icon(Icons.warning_amber_rounded, size: 18),
              selected: _onlyAtRisk,
              onSelected: (v) => setState(() => _onlyAtRisk = v),
            ),
            const Spacer(),
            Text(l10n.studentCount(rows.length), style: theme.textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          EmptyState(icon: Icons.filter_alt_off_outlined, message: l10n.noMatchingStudents)
        else
          Card.outlined(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: _ScrollableTable(
              child: DataTable(
                sortColumnIndex: _sortColumn,
                sortAscending: _ascending,
                headingRowColor: WidgetStatePropertyAll(theme.colorScheme.surfaceContainerHigh),
                columns: [
                  DataColumn(label: Text(l10n.colStudent), onSort: _sort),
                  DataColumn(label: Text(l10n.colStudentNo), onSort: _sort),
                  DataColumn(label: Text(l10n.statPresent), numeric: true, onSort: _sort),
                  DataColumn(label: Text(l10n.statAbsent), numeric: true, onSort: _sort),
                  DataColumn(label: Text(l10n.statRemaining), onSort: _sort),
                  const DataColumn(label: SizedBox.shrink()),
                ],
                rows: [
                  for (final s in rows)
                    DataRow(
                      cells: [
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.fullName, style: TextStyle(color: theme.colorScheme.primary)),
                              Text(s.email, style: theme.textTheme.bodySmall),
                            ],
                          ),
                          onTap: () => openStudent(context, s.studentId),
                        ),
                        DataCell(Text(s.studentNo ?? '')),
                        DataCell(Text('${s.attendance.present}')),
                        DataCell(Text('${s.attendance.absent}')),
                        DataCell(CompactAttendanceBar(summary: s.attendance)),
                        DataCell(_ResetMenu(student: s)),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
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
              children: [
                EmptyState(
                  icon: Icons.history,
                  message: l10n.noSessionsYet,
                  hint: l10n.noSessionsHint,
                  action: EmptyState.button(
                    icon: Icons.qr_code_2_rounded,
                    label: l10n.takeAttendance,
                    onPressed: () => context.push('/teacher/attendance'),
                  ),
                ),
              ],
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

/// Tablo geniş ekranı doldurur; sığmazsa yatay kaydırılır (sütunlar sıkışmaz).
class _ScrollableTable extends StatelessWidget {
  const _ScrollableTable({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: constraints.maxWidth),
        child: child,
      ),
    ),
  );
}
