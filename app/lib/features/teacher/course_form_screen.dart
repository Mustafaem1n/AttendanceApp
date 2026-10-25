import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../core/validators.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/error_banner.dart';
import '../../shared/schedule/format.dart';
import '../courses/models.dart';
import 'absence_limit_field.dart';
import 'courses_repository.dart';

/// Ders Ekle formu (FR-21). Üç kullanım:
/// - yeni ders: [courseId] yok
/// - mevcut derse şube ekleme: [courseId] var, [sectionId] yok
/// - şube düzenleme: ikisi de var
class CourseFormScreen extends ConsumerWidget {
  const CourseFormScreen({super.key, this.courseId, this.sectionId});

  final int? courseId;
  final int? sectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (courseId == null) return const _CourseForm();
    final course = ref.watch(courseProvider(courseId!));
    final l10n = AppLocalizations.of(context);
    return switch (course) {
      AsyncData(:final value) => _CourseForm(
        course: value,
        section: sectionId == null
            ? null
            : value.sections.where((s) => s.id == sectionId).firstOrNull,
      ),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(error is ApiException ? l10n.apiError(error) : l10n.errorUnknown)),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _SlotRow {
  _SlotRow(this.weekday, this.start, this.end);

  int weekday;
  TimeOfDay start;
  TimeOfDay end;

  bool get isValid => minutesOf(end) > minutesOf(start);
  Slot toSlot() => Slot(weekday: weekday, start: start, end: end);
}

class _CourseForm extends ConsumerStatefulWidget {
  const _CourseForm({this.course, this.section});

  final Course? course;
  final Section? section;

  @override
  ConsumerState<_CourseForm> createState() => _CourseFormState();
}

class _CourseFormState extends ConsumerState<_CourseForm> {
  final _formKey = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.course?.code);
  late final _name = TextEditingController(text: widget.course?.name);
  late final _section = TextEditingController(text: widget.section?.name);
  late final _classroom = TextEditingController(text: widget.section?.classroom);
  final _absenceLimit = TextEditingController();
  bool _qrAutoEnroll = true;
  late final List<_SlotRow> _slots = [
    for (final s in widget.section?.slots ?? const <Slot>[]) _SlotRow(s.weekday, s.start, s.end),
  ];
  bool _saving = false;
  bool _showSlotErrors = false;
  String? _error;
  List<ScheduleConflict> _conflicts = const [];

  bool get _isNewCourse => widget.course == null;
  bool get _isEdit => widget.section != null;

  @override
  void initState() {
    super.initState();
    if (_slots.isEmpty) {
      _slots.add(
        _SlotRow(0, const TimeOfDay(hour: 9, minute: 0), const TimeOfDay(hour: 10, minute: 0)),
      );
    }
  }

  @override
  void dispose() {
    for (final c in [_code, _name, _section, _classroom, _absenceLimit]) {
      c.dispose();
    }
    super.dispose();
  }

  void _addSlot() {
    final last = _slots.last;
    // Bir sonraki gün, aynı saatler: en sık kullanım
    setState(() => _slots.add(_SlotRow((last.weekday + 1) % 7, last.start, last.end)));
  }

  Future<void> _pickTime(_SlotRow row, {required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? row.start : row.end,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        // Süreyi koruyarak kaydır
        final duration = minutesOf(row.end) - minutesOf(row.start);
        row.start = picked;
        final end = minutesOf(picked) + (duration > 0 ? duration : 60);
        if (end < 24 * 60) row.end = TimeOfDay(hour: end ~/ 60, minute: end % 60);
      } else {
        row.end = picked;
      }
    });
  }

  SectionInput get _sectionInput => SectionInput(
    name: _section.text.trim().isEmpty ? null : _section.text.trim(),
    classroom: _classroom.text.trim().isEmpty ? null : _classroom.text.trim(),
    slots: [for (final r in _slots) r.toSlot()],
  );

  Future<void> _save() async {
    setState(() => _showSlotErrors = true);
    if (_saving || !_formKey.currentState!.validate() || _slots.any((r) => !r.isValid)) return;
    setState(() {
      _saving = true;
      _error = null;
      _conflicts = const [];
    });
    final repo = ref.read(coursesRepositoryProvider);
    try {
      final int courseId;
      if (_isNewCourse) {
        courseId = (await repo.create(
          code: _code.text,
          name: _name.text.trim(),
          absenceLimit: AbsenceLimitField.parse(_absenceLimit.text),
          qrAutoEnroll: _qrAutoEnroll,
          section: _sectionInput,
        )).id;
      } else if (_isEdit) {
        await repo.updateSection(widget.section!.id, _sectionInput);
        courseId = widget.course!.id;
      } else {
        courseId = (await repo.addSection(widget.course!.id, _sectionInput)).id;
      }
      invalidateTeacherCourses(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).saved)));
      // Yeni ders, aynı kodlu mevcut derse eklenmiş olabilir → o dersin sayfasına git
      context.pop();
      if (_isNewCourse) unawaited(context.push('/teacher/courses/$courseId'));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AppLocalizations.of(context).apiError(e);
        final raw = e.details['conflicts'];
        if (raw is List) {
          _conflicts = [for (final c in raw) ScheduleConflict.fromJson(c as Map<String, dynamic>)];
        }
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    const gap = SizedBox(height: 16);
    final title = _isNewCourse
        ? l10n.newCourse
        : _isEdit
        ? l10n.editSection
        : l10n.addSection;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) ...[
                        ErrorBanner(_error!),
                        if (_conflicts.isNotEmpty) _ConflictList(_conflicts),
                        gap,
                      ],
                      if (_isNewCourse) ...[
                        TextFormField(
                          controller: _name,
                          decoration: InputDecoration(labelText: '${l10n.courseNameLabel} *'),
                          textCapitalization: TextCapitalization.words,
                          validator: Validators.required(l10n),
                        ),
                        gap,
                        TextFormField(
                          controller: _code,
                          decoration: InputDecoration(
                            labelText: '${l10n.courseCodeLabel} *',
                            hintText: l10n.courseCodeHint,
                          ),
                          inputFormatters: [CourseCodeFormatter()],
                          autocorrect: false,
                          validator: Validators.courseCode(l10n),
                        ),
                        gap,
                      ] else
                        Card.filled(
                          margin: const EdgeInsets.only(bottom: 16),
                          child: ListTile(
                            leading: const Icon(Icons.menu_book_outlined),
                            title: Text('${widget.course!.code} · ${widget.course!.name}'),
                          ),
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _section,
                              decoration: InputDecoration(
                                labelText: l10n.sectionLabel,
                                helperText: l10n.sectionHint,
                                helperMaxLines: 2,
                              ),
                              maxLength: 20,
                              buildCounter: _noCounter,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _classroom,
                              decoration: InputDecoration(
                                labelText: l10n.classroomLabel,
                                hintText: l10n.classroomHint,
                              ),
                              maxLength: 50,
                              buildCounter: _noCounter,
                            ),
                          ),
                        ],
                      ),
                      gap,
                      Text(l10n.slotsLabel, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      for (var i = 0; i < _slots.length; i++)
                        _SlotRowEditor(
                          key: ObjectKey(_slots[i]),
                          row: _slots[i],
                          showError: _showSlotErrors,
                          canRemove: _slots.length > 1,
                          isLast: i == _slots.length - 1,
                          onChanged: () => setState(() {}),
                          onPickStart: () => _pickTime(_slots[i], start: true),
                          onPickEnd: () => _pickTime(_slots[i], start: false),
                          onAdd: _slots.length < 14 ? _addSlot : null,
                          onRemove: () => setState(() => _slots.removeAt(i)),
                        ),
                      if (_isNewCourse) ...[
                        gap,
                        AbsenceLimitField(controller: _absenceLimit),
                        QrAutoEnrollSwitch(
                          value: _qrAutoEnroll,
                          onChanged: (v) => setState(() => _qrAutoEnroll = v),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        child: _saving
                            ? const SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              )
                            : Text(l10n.save),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget? _noCounter(
    BuildContext _, {
    required int currentLength,
    required bool isFocused,
    required int? maxLength,
  }) => null;
}

class _SlotRowEditor extends StatelessWidget {
  const _SlotRowEditor({
    super.key,
    required this.row,
    required this.showError,
    required this.canRemove,
    required this.isLast,
    required this.onChanged,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onAdd,
    required this.onRemove,
  });

  final _SlotRow row;
  final bool showError;
  final bool canRemove;
  final bool isLast;
  final VoidCallback onChanged;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final VoidCallback? onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final invalid = showError && !row.isValid;

    Widget timeButton(String label, TimeOfDay value, VoidCallback onTap) => Expanded(
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          side: invalid ? BorderSide(color: scheme.error) : null,
        ),
        child: Text(formatTime(value), semanticsLabel: '$label ${formatTime(value)}'),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<int>(
                  initialValue: row.weekday,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.dayLabel, isDense: true),
                  items: [
                    for (var d = 0; d < 7; d++)
                      DropdownMenuItem(value: d, child: Text(weekdayName(l10n, d))),
                  ],
                  onChanged: (d) {
                    row.weekday = d!;
                    onChanged();
                  },
                ),
              ),
              const SizedBox(width: 8),
              timeButton(l10n.startLabel, row.start, onPickStart),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('–')),
              timeButton(l10n.endLabel, row.end, onPickEnd),
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                tooltip: l10n.removeSlot,
                onPressed: canRemove ? onRemove : null,
              ),
              if (isLast)
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  tooltip: l10n.addSlot,
                  onPressed: onAdd,
                )
              else
                const SizedBox(width: 48),
            ],
          ),
          if (invalid)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 12),
              child: Text(
                l10n.validationTimeOrder,
                style: TextStyle(color: scheme.error, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

class _ConflictList extends StatelessWidget {
  const _ConflictList(this.conflicts);

  final List<ScheduleConflict> conflicts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in conflicts)
            Text(
              c.courseCode == null
                  ? '• ${l10n.conflictSelf}'
                  : '• ${c.courseCode} ${sectionLabel(l10n, c.sectionName)} · '
                        '${slotText(l10n, Slot(weekday: c.weekday, start: c.start, end: c.end))}',
            ),
        ],
      ),
    );
  }
}
