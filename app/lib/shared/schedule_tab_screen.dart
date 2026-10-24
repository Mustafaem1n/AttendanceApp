import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/courses/models.dart';
import '../features/courses/terms_repository.dart';
import '../features/student/student_repository.dart';
import '../features/teacher/courses_repository.dart';
import '../l10n/app_localizations.dart';
import 'async_view.dart';
import 'schedule/schedule_view.dart';

/// "Ders programım" sekmesi: haftanın tamamı tek seferde.
class ScheduleTabScreen extends ConsumerWidget {
  const ScheduleTabScreen({super.key, required this.teacher});

  final bool teacher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = teacher ? teacherScheduleProvider : myScheduleProvider;
    final term = ref.watch(activeTermProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navSchedule),
        bottom: term.value == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(20),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
                    child: Text(term.value!.name, style: Theme.of(context).textTheme.bodySmall),
                  ),
                ),
              ),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future),
        child: AsyncView<List<ScheduleEntry>>(
          value: ref.watch(provider),
          onRetry: () => ref.invalidate(provider),
          data: (entries) => entries.isEmpty
              ? ListView(
                  children: [
                    EmptyState(
                      icon: Icons.calendar_month_outlined,
                      message: teacher ? l10n.noCoursesTeacher : l10n.noCoursesStudent,
                      action: EmptyState.button(
                        icon: Icons.add,
                        label: teacher ? l10n.newCourse : l10n.addCourse,
                        onPressed: () =>
                            context.push(teacher ? '/teacher/courses/new' : '/student/add-course'),
                      ),
                    ),
                  ],
                )
              : WeekScheduleView(
                  entries: entries,
                  showTeacher: !teacher,
                  onTap: (e) => context.push(
                    teacher ? '/teacher/courses/${e.courseId}' : '/student/courses/${e.courseId}',
                  ),
                ),
        ),
      ),
    );
  }
}
