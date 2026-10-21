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

/// Öğrenci "Derslerim": her ders için renkli devamsızlık barı (FR-81, FR-83).
class MyCoursesScreen extends ConsumerWidget {
  const MyCoursesScreen({super.key});

  Future<void> _leave(BuildContext context, WidgetRef ref, MyCourseAttendance c) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDialog(
      context,
      title: l10n.leaveCourse,
      body: l10n.leaveConfirm(c.courseCode),
      confirmLabel: l10n.leaveCourse,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(studentRepositoryProvider).leave(c.enrollmentId);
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
    final courses = ref.watch(myAttendanceProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myCourses)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/student/add-course'),
        icon: const Icon(Icons.add),
        label: Text(l10n.addCourse),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myAttendanceProvider.future),
        child: AsyncView(
          value: courses,
          onRetry: () => ref.invalidate(myAttendanceProvider),
          data: (list) => list.isEmpty
              ? ListView(
                  children: [
                    EmptyState(icon: Icons.menu_book_outlined, message: l10n.noCoursesStudent),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final c = list[i];
                    return Card.outlined(
                      clipBehavior: Clip.antiAlias,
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
                                        onTap: () => _leave(context, ref, c),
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
                  },
                ),
        ),
      ),
    );
  }
}
