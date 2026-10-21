import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/home_scaffold.dart';
import '../../shared/schedule/schedule_view.dart';
import '../courses/terms_repository.dart';
import 'courses_repository.dart';
import 'device_requests_tile.dart';

/// Öğretmen ana ekranı: haftalık program + "Yoklama Al" (FR-40).
class TeacherHomeScreen extends ConsumerWidget {
  const TeacherHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final schedule = ref.watch(teacherScheduleProvider);
    return HomeScaffold(
      primary: PrimaryHomeButton(
        icon: Icons.qr_code_2_rounded,
        label: l10n.takeAttendance,
        onPressed: () => context.push('/teacher/attendance'),
      ),
      actions: [
        QuickAction(
          icon: Icons.menu_book_outlined,
          label: l10n.myCourses,
          onTap: () => context.push('/teacher/courses'),
        ),
        const DeviceRequestsTile(),
      ],
      body: AsyncView(
        value: schedule,
        onRetry: () => ref
          ..invalidate(teacherScheduleProvider)
          ..invalidate(activeTermProvider),
        data: (entries) => entries.isEmpty
            ? EmptyState(
                icon: Icons.calendar_month_outlined,
                message: l10n.noCoursesTeacher,
                action: FilledButton.icon(
                  onPressed: () => context.push('/teacher/courses/new'),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.newCourse),
                ),
              )
            : ScheduleView(
                entries: entries,
                onTap: (e) => context.push('/teacher/courses/${e.courseId}'),
              ),
      ),
    );
  }
}
