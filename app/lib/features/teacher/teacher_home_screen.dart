import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/home_scaffold.dart';
import '../../shared/layout.dart';
import '../dashboard/dashboard_screen.dart';
import '../../shared/section_header.dart';
import 'courses_repository.dart';
import 'courses_screen.dart';

/// Öğretmen ana sayfası: "Yoklama Al" + Derslerim. Program "Ders programım" sekmesinde,
/// cihaz talepleri Profil → Talepler'dedir.
class TeacherHomeScreen extends ConsumerWidget {
  const TeacherHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Web paneli (geniş ekran): gösterge paneli
    if (isWideLayout(context)) return const StaffDashboard();
    final l10n = AppLocalizations.of(context);
    final courses = ref.watch(teacherCoursesProvider);
    final newCourse = TextButton.icon(
      onPressed: () => context.push('/teacher/courses/new'),
      icon: const Icon(Icons.add),
      label: Text(l10n.newCourse),
    );
    return HomeScaffold(
      showSettings: false,
      primary: PrimaryHomeButton(
        icon: Icons.qr_code_2_rounded,
        label: l10n.takeAttendance,
        onPressed: () => context.push('/teacher/attendance'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(teacherCoursesProvider.future),
        child: AsyncView(
          value: courses,
          onRetry: () => ref.invalidate(teacherCoursesProvider),
          skeleton: const SkeletonCards(),
          data: (list) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              SectionHeader(title: l10n.myCourses, action: newCourse),
              if (list.isEmpty)
                EmptyState(
                  icon: Icons.menu_book_outlined,
                  message: l10n.noCoursesTeacher,
                  action: EmptyState.button(
                    icon: Icons.add,
                    label: l10n.newCourse,
                    onPressed: () => context.push('/teacher/courses/new'),
                  ),
                ),
              for (final c in list)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: TeacherCourseCard(c)),
            ],
          ),
        ),
      ),
    );
  }
}
