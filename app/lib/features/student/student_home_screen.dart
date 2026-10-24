import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/home_scaffold.dart';
import '../../shared/section_header.dart';
import '../attendance/attendance_repository.dart';
import 'my_course_card.dart';
import 'student_repository.dart';

/// Öğrenci ana sayfası: "Yoklamaya Katıl" + Derslerim (devamsızlık barlarıyla).
/// Haftalık program "Ders programım" sekmesindedir.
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
    final courses = ref.watch(myAttendanceProvider);
    final active = ref.watch(activeSessionProvider).value;
    final canJoin = active != null && !active.alreadyMarked;
    final addCourse = TextButton.icon(
      onPressed: () => context.push('/student/add-course'),
      icon: const Icon(Icons.add),
      label: Text(l10n.addCourse),
    );

    return HomeScaffold(
      showSettings: false,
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
      body: RefreshIndicator(
        onRefresh: () {
          ref.invalidate(activeSessionProvider);
          return ref.refresh(myAttendanceProvider.future);
        },
        child: AsyncView(
          value: courses,
          onRetry: () => ref.invalidate(myAttendanceProvider),
          data: (list) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              SectionHeader(title: l10n.myCourses, action: addCourse),
              if (list.isEmpty)
                EmptyState(
                  icon: Icons.menu_book_outlined,
                  message: l10n.noCoursesStudent,
                  action: EmptyState.button(
                    icon: Icons.add,
                    label: l10n.addCourse,
                    onPressed: () => context.push('/student/add-course'),
                  ),
                ),
              for (final c in list)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: MyCourseCard(c)),
            ],
          ),
        ),
      ),
    );
  }
}
