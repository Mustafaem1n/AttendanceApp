import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/layout.dart';
import '../../shared/schedule/format.dart';
import 'courses_repository.dart';

/// Geniş ekranda ders sayfalarının solunda ders/şube ağacı (liste + detay yan yana).
/// Hangi ders ve şubede olunduğunu da gösterir. Telefonda yalnızca `child`.
class CourseSplit extends ConsumerWidget {
  const CourseSplit({super.key, required this.courseId, this.sectionId, required this.child});

  final int courseId;
  final int? sectionId;
  final Widget child;

  static const paneWidth = 280.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isWideLayout(context)) return child;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final courses = ref.watch(teacherCoursesProvider);
    return Row(
      children: [
        SizedBox(
          width: paneWidth,
          child: Material(
            color: theme.colorScheme.surfaceContainerLow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                  child: Row(
                    children: [
                      Expanded(child: Text(l10n.myCourses, style: theme.textTheme.titleMedium)),
                      IconButton(
                        tooltip: l10n.newCourse,
                        icon: const Icon(Icons.add),
                        onPressed: () => context.push('/teacher/courses/new'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: AsyncView(
                    value: courses,
                    onRetry: () => ref.invalidate(teacherCoursesProvider),
                    data: (list) => ListView(
                      padding: const EdgeInsets.only(bottom: 16),
                      children: [
                        for (final c in list) ...[
                          ListTile(
                            selected: c.id == courseId && sectionId == null,
                            selectedTileColor: theme.colorScheme.secondaryContainer,
                            leading: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: courseColor(context, c.id),
                                shape: BoxShape.circle,
                                border: Border.all(color: theme.colorScheme.outline),
                              ),
                            ),
                            title: Text(c.code, style: theme.textTheme.titleSmall),
                            subtitle: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            onTap: () => context.go('/teacher/courses/${c.id}'),
                          ),
                          if (c.id == courseId)
                            for (final s in c.sections)
                              ListTile(
                                dense: true,
                                selected: s.id == sectionId,
                                selectedTileColor: theme.colorScheme.secondaryContainer,
                                contentPadding: const EdgeInsets.only(left: 48, right: 16),
                                title: Text(sectionLabel(l10n, s.name)),
                                trailing: Text(
                                  '${s.studentCount}',
                                  style: theme.textTheme.labelSmall,
                                ),
                                onTap: () =>
                                    context.go('/teacher/courses/${c.id}/sections/${s.id}'),
                              ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(child: child),
      ],
    );
  }
}
