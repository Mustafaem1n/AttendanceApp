import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/layout.dart';
import '../../shared/schedule/format.dart';
import '../courses/models.dart';
import 'courses_repository.dart';

/// Öğretmen "Derslerim": aynı kodun şubeleri tek kart altında (FR-22).
class CoursesScreen extends ConsumerWidget {
  const CoursesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final courses = ref.watch(teacherCoursesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myCourses)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/teacher/courses/new'),
        icon: const Icon(Icons.add),
        label: Text(l10n.newCourse),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(teacherCoursesProvider.future),
        child: AsyncView(
          value: courses,
          onRetry: () => ref.invalidate(teacherCoursesProvider),
          skeleton: const SkeletonCards(),
          data: (list) => list.isEmpty
              ? ListView(
                  children: [
                    EmptyState(
                      icon: Icons.menu_book_outlined,
                      message: l10n.noCoursesTeacher,
                      action: EmptyState.button(
                        icon: Icons.add,
                        label: l10n.newCourse,
                        onPressed: () => context.push('/teacher/courses/new'),
                      ),
                    ),
                  ],
                )
              : isWideLayout(context)
              // Web paneli: kart ızgarası
              ? LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 16.0;
                    final width = constraints.maxWidth - 48;
                    final columns = (width / 400).floor().clamp(1, 4);
                    final cardWidth = (width - gap * (columns - 1)) / columns;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
                      children: [
                        Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final c in list)
                              SizedBox(width: cardWidth, child: TeacherCourseCard(c)),
                          ],
                        ),
                      ],
                    );
                  },
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => TeacherCourseCard(list[i]),
                ),
        ),
      ),
    );
  }
}

class TeacherCourseCard extends StatelessWidget {
  const TeacherCourseCard(this.course, {super.key});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card.outlined(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/teacher/courses/${course.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: courseColor(context, course.id),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(course.code, style: theme.textTheme.labelLarge),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(course.name, style: theme.textTheme.titleMedium)),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 8),
              for (final s in course.sections)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${sectionLabel(l10n, s.name)} → '
                    '${s.slots.map((slot) => slotText(l10n, slot)).join(', ')}'
                    ' · ${l10n.studentCount(s.studentCount)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
