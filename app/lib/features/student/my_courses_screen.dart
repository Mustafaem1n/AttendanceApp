import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/schedule/format.dart';
import '../courses/models.dart';
import 'student_repository.dart';

/// Öğrenci "Derslerim". Devamsızlık barları Faz 5'te eklenecek.
class MyCoursesScreen extends ConsumerWidget {
  const MyCoursesScreen({super.key});

  Future<void> _leave(BuildContext context, WidgetRef ref, Enrollment e) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDialog(
      context,
      title: l10n.leaveCourse,
      body: l10n.leaveConfirm(e.courseCode),
      confirmLabel: l10n.leaveCourse,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(studentRepositoryProvider).leave(e.id);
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
    final enrollments = ref.watch(myEnrollmentsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myCourses)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/student/add-course'),
        icon: const Icon(Icons.add),
        label: Text(l10n.addCourse),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myEnrollmentsProvider.future),
        child: AsyncView(
          value: enrollments,
          onRetry: () => ref.invalidate(myEnrollmentsProvider),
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
                    final e = list[i];
                    return Card.outlined(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${e.courseCode} · ${e.courseName}',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    [
                                      sectionLabel(l10n, e.section.name),
                                      ?e.section.classroom,
                                      e.teacherName,
                                    ].join(' · '),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 4),
                                  for (final slot in e.section.slots) Text(slotText(l10n, slot)),
                                ],
                              ),
                            ),
                            PopupMenuButton<void>(
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  onTap: () => _leave(context, ref, e),
                                  child: Text(l10n.leaveCourse),
                                ),
                              ],
                            ),
                          ],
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
