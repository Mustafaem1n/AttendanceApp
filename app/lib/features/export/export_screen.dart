import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../core/file_saver/file_saver.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/error_banner.dart';
import '../../shared/schedule/format.dart';
import '../courses/models.dart';
import '../courses/terms_repository.dart';
import '../teacher/courses_repository.dart';
import 'export_repository.dart';

/// Devam matrisi dışa aktarımı: ders/şube, tarih aralığı, CSV/XLSX (FR-90 … FR-95).
class ExportScreen extends ConsumerWidget {
  const ExportScreen({super.key, required this.courseId});

  final int courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final course = ref.watch(courseProvider(courseId));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.exportTitle)),
      body: AsyncView(
        value: course,
        onRetry: () => ref.invalidate(courseProvider(courseId)),
        data: (c) => _ExportForm(course: c, term: ref.watch(activeTermProvider).value),
      ),
    );
  }
}

class _ExportForm extends ConsumerStatefulWidget {
  const _ExportForm({required this.course, this.term});

  final Course course;
  final Term? term;

  @override
  ConsumerState<_ExportForm> createState() => _ExportFormState();
}

class _ExportFormState extends ConsumerState<_ExportForm> {
  int? _sectionId; // null = tüm şubeler
  DateTimeRange? _range; // null = tüm dönem
  ExportFormat _format = ExportFormat.xlsx;
  bool _busy = false;
  String? _error;
  final _buttonKey = GlobalKey();

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final term = widget.term;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: term?.startDate ?? DateTime(now.year - 1),
      lastDate: term?.endDate ?? DateTime(now.year + 1),
      initialDateRange: _range,
    );
    if (picked != null) setState(() => _range = picked);
  }

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    final box = _buttonKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await ref
          .read(exportRepositoryProvider)
          .download(
            courseId: widget.course.id,
            sectionId: _sectionId,
            format: _format,
            from: _range?.start,
            to: _range?.end,
          );
      await ref.read(fileSaverProvider)(file.bytes, file.filename, file.mimeType, origin: origin);
      if (mounted) showSnack(context, l10n.exportReady(file.filename));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = l10n.apiError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final format = DateFormat.yMMMd(l10n.localeName);
    final sections = widget.course.sections.where((s) => !s.isArchived).toList();
    final rangeText = _range == null
        ? '${l10n.wholeTerm}${widget.term == null ? '' : ' (${widget.term!.name})'}'
        : '${format.format(_range!.start)} – ${format.format(_range!.end)}';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('${widget.course.code} · ${widget.course.name}', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(l10n.exportInfo, style: theme.textTheme.bodySmall),
        const SizedBox(height: 24),
        if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
        DropdownButtonFormField<int?>(
          initialValue: _sectionId,
          decoration: InputDecoration(labelText: l10n.exportScope),
          items: [
            DropdownMenuItem(value: null, child: Text(l10n.allSections)),
            for (final s in sections)
              DropdownMenuItem(value: s.id, child: Text(sectionLabel(l10n, s.name))),
          ],
          onChanged: (v) => setState(() => _sectionId = v),
        ),
        const SizedBox(height: 16),
        InputDecorator(
          decoration: InputDecoration(labelText: l10n.dateRange),
          child: Row(
            children: [
              Expanded(child: Text(rangeText)),
              if (_range != null)
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: l10n.wholeTerm,
                  onPressed: () => setState(() => _range = null),
                ),
              IconButton(
                icon: const Icon(Icons.date_range),
                tooltip: l10n.dateRange,
                onPressed: _pickRange,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.formatLabel, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<ExportFormat>(
          segments: [
            ButtonSegment(value: ExportFormat.xlsx, label: Text(l10n.formatXlsx)),
            ButtonSegment(value: ExportFormat.csv, label: Text(l10n.formatCsv)),
          ],
          selected: {_format},
          onSelectionChanged: (s) => setState(() => _format = s.first),
        ),
        const SizedBox(height: 32),
        FilledButton.icon(
          key: _buttonKey,
          onPressed: _busy ? null : _export,
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download),
          label: Text(l10n.exportAction),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        ),
      ],
    );
  }
}
