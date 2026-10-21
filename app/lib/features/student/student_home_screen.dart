import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/home_scaffold.dart';
import '../../shared/schedule/schedule_view.dart';
import 'student_repository.dart';

/// Öğrenci ana ekranı: kendi programı + "Yoklamaya Katıl" (FR-41).
class StudentHomeScreen extends ConsumerWidget {
  const StudentHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final schedule = ref.watch(myScheduleProvider);
    return HomeScaffold(
      // TODO(Faz 4): /me/active-session ile açık yoklama varken aktif olacak.
      primary: PrimaryHomeButton(
        icon: Icons.qr_code_scanner_rounded,
        label: l10n.joinAttendance,
        caption: l10n.noOpenSession,
      ),
      actions: [
        QuickAction(
          icon: Icons.menu_book_outlined,
          label: l10n.myCourses,
          onTap: () => context.push('/student/courses'),
        ),
        QuickAction(
          icon: Icons.add,
          label: l10n.addCourse,
          onTap: () => context.push('/student/add-course'),
        ),
      ],
      body: AsyncView(
        value: schedule,
        onRetry: () => ref.invalidate(myScheduleProvider),
        data: (entries) => entries.isEmpty
            ? EmptyState(
                icon: Icons.calendar_month_outlined,
                message: l10n.noCoursesStudent,
                action: FilledButton.icon(
                  onPressed: () => context.push('/student/add-course'),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addCourse),
                ),
              )
            : ScheduleView(entries: entries, showTeacher: true),
      ),
    );
  }
}
