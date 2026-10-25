import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../core/validators.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/schedule/format.dart';
import '../courses/models.dart';
import 'absence_limit_field.dart';
import 'courses_repository.dart';

class CourseDetailScreen extends ConsumerWidget {
  const CourseDetailScreen({super.key, required this.courseId});

  final int courseId;

  Future<void> _delete(BuildContext context, WidgetRef ref, Course course) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDialog(
      context,
      title: l10n.deleteCourse,
      body: l10n.deleteCourseConfirm(course.code),
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      final result = await ref.read(coursesRepositoryProvider).delete(course.id);
      invalidateTeacherCourses(ref);
      if (!context.mounted) return;
      showSnack(context, result == 'archived' ? l10n.resultArchived : l10n.resultDeleted);
      context.pop();
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, l10n.apiError(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final course = ref.watch(courseProvider(courseId));
    final value = course.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(value?.code ?? ''),
        actions: [
          if (value != null)
            IconButton(
              icon: const Icon(Icons.grid_on_outlined),
              tooltip: l10n.attendanceTable,
              onPressed: () => context.push('/teacher/courses/$courseId/matrix'),
            ),
          if (value != null)
            IconButton(
              icon: const Icon(Icons.download_outlined),
              tooltip: l10n.exportTitle,
              onPressed: () => context.push('/teacher/courses/$courseId/export'),
            ),
          if (value != null && !value.isArchived) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: l10n.editCourse,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _EditCourseDialog(course: value),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.deleteCourse,
              onPressed: () => _delete(context, ref, value),
            ),
          ],
        ],
      ),
      floatingActionButton: value == null || value.isArchived
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push('/teacher/courses/$courseId/sections/new'),
              icon: const Icon(Icons.add),
              label: Text(l10n.addSection),
            ),
      body: AsyncView(
        value: course,
        onRetry: () => ref.invalidate(courseProvider(courseId)),
        data: (c) {
          final sections = c.sections.where((s) => !s.isArchived).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Text(c.name, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                c.absenceLimit == null
                    ? l10n.noAbsenceLimit
                    : l10n.absenceLimitInfo(c.absenceLimit!),
              ),
              Text(c.qrAutoEnroll ? l10n.qrAutoEnrollOn : l10n.qrAutoEnrollOff),
              const SizedBox(height: 16),
              for (final s in sections) _SectionCard(course: c, section: s),
            ],
          );
        },
      ),
    );
  }
}

class _SectionCard extends ConsumerWidget {
  const _SectionCard({required this.course, required this.section});

  final Course course;
  final Section section;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDialog(
      context,
      title: l10n.deleteSection,
      body: l10n.deleteSectionConfirm,
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      final result = await ref.read(coursesRepositoryProvider).deleteSection(section.id);
      invalidateTeacherCourses(ref);
      if (context.mounted) {
        showSnack(context, result == 'archived' ? l10n.resultArchived : l10n.resultDeleted);
      }
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, l10n.apiError(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final base = '/teacher/courses/${course.id}/sections/${section.id}';
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    [sectionLabel(l10n, section.name), ?section.classroom].join(' · '),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: l10n.editSection,
                  onPressed: () => context.push('$base/edit'),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.deleteSection,
                  onPressed: () => _delete(context, ref),
                ),
              ],
            ),
            for (final slot in section.slots)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    const Icon(Icons.schedule, size: 16),
                    const SizedBox(width: 6),
                    Flexible(child: Text(slotText(l10n, slot))),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.push(base),
                icon: const Icon(Icons.people_outline),
                label: Text(l10n.studentCount(section.studentCount)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditCourseDialog extends ConsumerStatefulWidget {
  const _EditCourseDialog({required this.course});

  final Course course;

  @override
  ConsumerState<_EditCourseDialog> createState() => _EditCourseDialogState();
}

class _EditCourseDialogState extends ConsumerState<_EditCourseDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.course.code);
  late final _name = TextEditingController(text: widget.course.name);
  late final _absenceLimit = TextEditingController(
    text: AbsenceLimitField.format(widget.course.absenceLimit),
  );
  late bool _qrAutoEnroll = widget.course.qrAutoEnroll;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _absenceLimit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(coursesRepositoryProvider)
          .update(
            widget.course.id,
            code: _code.text,
            name: _name.text.trim(),
            absenceLimit: AbsenceLimitField.parse(_absenceLimit.text),
            qrAutoEnroll: _qrAutoEnroll,
          );
      invalidateTeacherCourses(ref);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = AppLocalizations.of(context).apiError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.editCourse),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null)
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: l10n.courseNameLabel),
              validator: Validators.required(l10n),
            ),
            TextFormField(
              controller: _code,
              decoration: InputDecoration(labelText: l10n.courseCodeLabel),
              inputFormatters: [CourseCodeFormatter()],
              validator: Validators.courseCode(l10n),
            ),
            const SizedBox(height: 16),
            AbsenceLimitField(controller: _absenceLimit),
            QrAutoEnrollSwitch(
              value: _qrAutoEnroll,
              onChanged: (v) => setState(() => _qrAutoEnroll = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
      ],
    );
  }
}
