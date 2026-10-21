import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/home_scaffold.dart';
import '../../shared/schedule/schedule_view.dart';
import '../attendance/attendance_repository.dart';
import 'student_repository.dart';

/// Öğrenci ana ekranı: kendi programı + "Yoklamaya Katıl" (FR-41).
class StudentHomeScreen extends ConsumerStatefulWidget {
  const StudentHomeScreen({super.key});

  /// Açık yoklama kontrolü (Faz 7'de push bildirimi de tetikleyecek).
  static const pollInterval = Duration(seconds: 15);

  @override
  ConsumerState<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends ConsumerState<StudentHomeScreen> {
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(
      StudentHomeScreen.pollInterval,
      (_) => ref.invalidate(activeSessionProvider),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final schedule = ref.watch(myScheduleProvider);
    final active = ref.watch(activeSessionProvider).value;
    final canJoin = active != null && !active.alreadyMarked;

    return HomeScaffold(
      primary: PrimaryHomeButton(
        icon: Icons.qr_code_scanner_rounded,
        label: l10n.joinAttendance,
        onPressed: canJoin ? () => context.push('/student/scan') : null,
        caption: switch (active) {
          null => l10n.noOpenSession,
          _ when active.alreadyMarked => l10n.alreadyJoinedCaption,
          _ => l10n.activeSessionCaption(active.courseCode),
        },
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
