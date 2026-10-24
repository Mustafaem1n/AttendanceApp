import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/schedule/format.dart';
import '../attendance/attendance_repository.dart';
import 'attendance_matrix_repository.dart';
import 'courses_repository.dart';
import 'student_detail_screen.dart';

/// Devam tablosu: öğrenciler × kapanmış yoklamalar. Hücreye tıklayınca Geldi ↔ Gelmedi
/// (kaydedilir, denetim izine yazılır, geri alınabilir). Dışa aktarmanın ekrandaki hali.
class AttendanceMatrixScreen extends ConsumerStatefulWidget {
  const AttendanceMatrixScreen({super.key, required this.courseId, this.sectionId});

  final int courseId;
  final int? sectionId;

  @override
  ConsumerState<AttendanceMatrixScreen> createState() => _AttendanceMatrixScreenState();
}

class _AttendanceMatrixScreenState extends ConsumerState<AttendanceMatrixScreen> {
  /// Bu ekranda yapılan düzeltmeler: kayıt → yeni durum (sunucuya kaydedildi).
  final _edits = <int, bool>{};
  final _saving = <int>{};

  MatrixQuery get _query => (courseId: widget.courseId, sectionId: widget.sectionId);

  Future<void> _toggle(MatrixRow row, MatrixCell cell) async {
    final id = cell.recordId;
    if (id == null || _saving.contains(id)) return;
    final l10n = AppLocalizations.of(context);
    final current = _edits[id] ?? cell.present ?? false;
    Future<bool> save(bool present) async {
      setState(() => _saving.add(id));
      try {
        await ref.read(attendanceRepositoryProvider).setPresent(id, present: present);
        if (mounted) setState(() => _edits[id] = present);
        return true;
      } on ApiException catch (e) {
        if (mounted) showSnack(context, l10n.apiError(e));
        return false;
      } finally {
        if (mounted) setState(() => _saving.remove(id));
      }
    }

    if (!await save(!current) || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(!current ? l10n.markedPresent(row.name) : l10n.markedAbsent(row.name)),
          action: SnackBarAction(label: l10n.undo, onPressed: () => save(current)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final matrix = ref.watch(attendanceMatrixProvider(_query));
    final course = ref
        .watch(teacherCoursesProvider)
        .value
        ?.where((c) => c.id == widget.courseId)
        .firstOrNull;
    final base = '/teacher/courses/${widget.courseId}';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          [l10n.attendanceTable, course?.code ?? matrix.value?.title].nonNulls.join(' · '),
        ),
        actions: [
          if (course != null && course.sections.length > 1)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: DropdownButton<int?>(
                value: widget.sectionId,
                underline: const SizedBox.shrink(),
                items: [
                  DropdownMenuItem(value: null, child: Text(l10n.allSections)),
                  for (final s in course.sections)
                    DropdownMenuItem(value: s.id, child: Text(sectionLabel(l10n, s.name))),
                ],
                onChanged: (id) =>
                    context.go(id == null ? '$base/matrix' : '$base/matrix?section=$id'),
              ),
            ),
          IconButton(
            tooltip: l10n.exportTitle,
            icon: const Icon(Icons.download_outlined),
            onPressed: () => context.push('$base/export'),
          ),
          IconButton(
            tooltip: l10n.retry,
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _edits.clear();
              ref.invalidate(attendanceMatrixProvider(_query));
            },
          ),
        ],
      ),
      body: AsyncView(
        value: matrix,
        onRetry: () => ref.invalidate(attendanceMatrixProvider(_query)),
        data: (m) => m.columns.isEmpty
            ? EmptyState(
                icon: Icons.grid_on_outlined,
                message: l10n.matrixEmpty,
                action: EmptyState.button(
                  icon: Icons.qr_code_2_rounded,
                  label: l10n.takeAttendance,
                  onPressed: () => context.push('/teacher/attendance'),
                ),
              )
            : m.rows.isEmpty
            ? EmptyState(
                icon: Icons.people_outline,
                message: l10n.noStudents,
                hint: course == null ? null : l10n.noStudentsHint(course.code),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Text(l10n.matrixHint, style: Theme.of(context).textTheme.bodySmall),
                  ),
                  Expanded(
                    child: _MatrixTable(matrix: m, edits: _edits, saving: _saving, onTap: _toggle),
                  ),
                ],
              ),
      ),
    );
  }
}

class _MatrixTable extends StatelessWidget {
  const _MatrixTable({
    required this.matrix,
    required this.edits,
    required this.saving,
    required this.onTap,
  });

  final AttendanceMatrix matrix;
  final Map<int, bool> edits;
  final Set<int> saving;
  final void Function(MatrixRow, MatrixCell) onTap;

  static const rowHeight = 40.0;
  static const headerHeight = 48.0;
  static const nameWidth = 240.0;
  static const cellWidth = 64.0;
  static const totalWidth = 72.0;

  bool? _present(MatrixCell c) => c.recordId == null ? null : edits[c.recordId] ?? c.present;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final border = BorderSide(color: scheme.outlineVariant);

    Widget headerCell(String text, double width, {String? tooltip}) => Tooltip(
      message: tooltip ?? text,
      child: Container(
        width: width,
        height: headerHeight,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          border: Border(bottom: border),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    );

    // Sol sabit sütun: öğrenci adı + numara (yatay kaydırmada yerinde kalır)
    final names = Column(
      children: [
        headerCell(l10n.colStudent, nameWidth),
        for (final r in matrix.rows)
          InkWell(
            onTap: () => openStudent(context, r.studentId),
            child: Container(
              width: nameWidth,
              height: rowHeight,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                border: Border(bottom: border, right: border),
              ),
              child: Text(
                r.studentNo.isEmpty ? r.name : '${r.name} · ${r.studentNo}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
    );

    Widget cell(MatrixRow row, MatrixCell c) {
      final present = _present(c);
      final busy = c.recordId != null && saving.contains(c.recordId);
      final (bg, fg, mark) = switch (present) {
        true => (const Color(0xFF2E7D32), Colors.white, '+'),
        false => (scheme.error, scheme.onError, '−'),
        null => (Colors.transparent, scheme.outline, ''),
      };
      final tile = InkWell(
        onTap: c.recordId == null ? null : () => onTap(row, c),
        child: Container(
          width: cellWidth,
          height: rowHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(bottom: border, right: border),
          ),
          child: Container(
            width: 32,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
            child: busy
                ? SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                : Text(
                    mark,
                    style: TextStyle(color: fg, fontWeight: FontWeight.bold),
                  ),
          ),
        ),
      );
      return present == null ? Tooltip(message: l10n.matrixNotInSection, child: tile) : tile;
    }

    Widget total(String text, {Color? color}) => Container(
      width: totalWidth,
      height: rowHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(border: Border(bottom: border)),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );

    final grid = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final c in matrix.columns) headerCell(c.label.replaceFirst(' ', '\n'), cellWidth),
            headerCell(l10n.statPresent, totalWidth),
            headerCell(l10n.statAbsent, totalWidth),
            headerCell(l10n.statRemaining, totalWidth),
          ],
        ),
        for (final r in matrix.rows)
          Builder(
            builder: (context) {
              final states = [for (final c in r.cells) _present(c)];
              final present = states.where((s) => s == true).length;
              final absent = states.where((s) => s == false).length;
              final limit = r.summary.absenceLimit;
              final remaining = limit == null ? null : limit - absent;
              return Row(
                children: [
                  for (final c in r.cells) cell(r, c),
                  total('$present'),
                  total('$absent', color: absent > 0 ? scheme.error : null),
                  total(
                    remaining == null ? '–' : '$remaining',
                    color: remaining != null && remaining <= 0 ? scheme.error : null,
                  ),
                ],
              );
            },
          ),
      ],
    );

    return Scrollbar(
      child: SingleChildScrollView(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            names,
            Expanded(
              child: Scrollbar(
                notificationPredicate: (n) => n.depth == 0,
                child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: grid),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
