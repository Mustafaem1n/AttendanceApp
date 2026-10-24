import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../core/validators.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../courses/models.dart';
import '../courses/terms_repository.dart';

/// Dönem yönetimi (FR-20). Aktif dönem tek tanedir.
class TermsScreen extends ConsumerWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final format = DateFormat.yMMMd(l10n.localeName);
    final terms = ref.watch(termsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.termsTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showDialog<void>(context: context, builder: (_) => const TermDialog()),
        icon: const Icon(Icons.add),
        label: Text(l10n.newTerm),
      ),
      body: AsyncView(
        value: terms,
        onRetry: () => ref.invalidate(termsProvider),
        data: (list) => list.isEmpty
            ? EmptyState(
                icon: Icons.date_range_outlined,
                message: l10n.noTerms,
                action: EmptyState.button(
                  icon: Icons.add,
                  label: l10n.newTerm,
                  onPressed: () =>
                      showDialog<void>(context: context, builder: (_) => const TermDialog()),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final t = list[i];
                  return ListTile(
                    leading: Icon(
                      t.isActive ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: t.isActive ? Theme.of(context).colorScheme.primary : null,
                    ),
                    title: Text(t.name),
                    subtitle: Text('${format.format(t.startDate)} – ${format.format(t.endDate)}'),
                    trailing: t.isActive
                        ? Chip(label: Text(l10n.activeBadge))
                        : const Icon(Icons.edit_outlined),
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => TermDialog(term: t),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class TermDialog extends ConsumerStatefulWidget {
  const TermDialog({super.key, this.term});

  final Term? term;

  @override
  ConsumerState<TermDialog> createState() => _TermDialogState();
}

class _TermDialogState extends ConsumerState<TermDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.term?.name);
  late DateTime? _start = widget.term?.startDate;
  late DateTime? _end = widget.term?.endDate;
  late bool _active = widget.term?.isActive ?? true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool start}) async {
    final initial = (start ? _start : _end) ?? _start ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => start ? _start = picked : _end = picked);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    if (_start == null || _end == null) {
      return setState(() => _error = l10n.validationRequired);
    }
    if (!_end!.isAfter(_start!)) return setState(() => _error = l10n.validationDateOrder);
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(termsRepositoryProvider);
    try {
      if (widget.term == null) {
        await repo.create(_name.text.trim(), _start!, _end!, active: _active);
      } else {
        await repo.update(widget.term!.id, _name.text.trim(), _start!, _end!, active: _active);
      }
      ref
        ..invalidate(termsProvider)
        ..invalidate(activeTermProvider);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = l10n.apiError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final format = DateFormat.yMMMd(l10n.localeName);
    Widget dateField(String label, DateTime? value, bool start) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.event_outlined),
      title: Text(label),
      subtitle: Text(value == null ? '—' : format.format(value)),
      onTap: () => _pick(start: start),
    );

    return AlertDialog(
      title: Text(widget.term == null ? l10n.newTerm : l10n.editTerm),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null)
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            TextFormField(
              controller: _name,
              decoration: InputDecoration(
                labelText: l10n.termNameLabel,
                hintText: l10n.termNameHint,
              ),
              validator: Validators.required(l10n),
            ),
            dateField(l10n.startDateLabel, _start, true),
            dateField(l10n.endDateLabel, _end, false),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.makeActive),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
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
