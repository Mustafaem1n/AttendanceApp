import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/attendance_bar.dart';
import '../../shared/schedule/format.dart';
import '../absence/models.dart';
import 'student_repository.dart';

/// Öğrencinin ders kartı: ad, kod, şube, renkli devamsızlık barı (FR-81, FR-83).
class MyCourseCard extends ConsumerWidget {
  const MyCourseCard(this.course, {super.key});

  final MyCourseAttendance course;

  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDialog(
      context,
      title: l10n.leaveCourse,
      body: l10n.leaveConfirm(course.courseCode),
      confirmLabel: l10n.leaveCourse,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(studentRepositoryProvider).leave(course.enrollmentId);
      invalidateStudentCourses(ref);
      if (context.mounted) showSnack(context, l10n.leftSnack);
    } on ApiException catch (err) {
      if (context.mounted) showSnack(context, l10n.apiError(err));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = course;
    return Card.outlined(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => context.push('/student/courses/${c.courseId}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${c.courseCode} · ${c.courseName}',
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          '${sectionLabel(l10n, c.sectionName)} · ${c.teacherName}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<void>(
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        onTap: () => _leave(context, ref),
                        child: Text(l10n.leaveCourse),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: AttendanceBar(summary: c.summary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
