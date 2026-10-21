import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/schedule/format.dart';
import 'courses_repository.dart';

/// Şube detayı: kayıtlı öğrenciler (FR-43). Devamsızlık sayıları Faz 5'te eklenecek.
class SectionStudentsScreen extends ConsumerWidget {
  const SectionStudentsScreen({super.key, required this.courseId, required this.sectionId});

  final int courseId;
  final int sectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final course = ref.watch(courseProvider(courseId)).value;
    final section = course?.sections.where((s) => s.id == sectionId).firstOrNull;
    final students = ref.watch(sectionStudentsProvider(sectionId));
    return Scaffold(
      appBar: AppBar(
        title: Text(
          course == null ? l10n.students : '${course.code} · ${sectionLabel(l10n, section?.name)}',
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(sectionStudentsProvider(sectionId).future),
        child: AsyncView(
          value: students,
          onRetry: () => ref.invalidate(sectionStudentsProvider(sectionId)),
          data: (list) => list.isEmpty
              ? ListView(
                  children: [EmptyState(icon: Icons.people_outline, message: l10n.noStudents)],
                )
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final s = list[i];
                    return ListTile(
                      leading: CircleAvatar(child: Text(s.firstName.characters.first)),
                      title: Text(s.fullName),
                      subtitle: Text([s.studentNo, s.email].nonNulls.join(' · ')),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
