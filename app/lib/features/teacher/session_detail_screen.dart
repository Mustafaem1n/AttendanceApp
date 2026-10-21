import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/attendance_bar.dart';
import '../absence/models.dart';
import '../attendance/attendance_repository.dart';
import 'courses_repository.dart';

/// Oturum Detayı: öğrenci bazlı Geldi/Gelmedi, dokunarak değiştirme (FR-72).
class SessionDetailScreen extends ConsumerStatefulWidget {
  const SessionDetailScreen({super.key, required this.sessionId, required this.sectionId});

  final int sessionId;
  final int sectionId;

  @override
  ConsumerState<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  /// Değişikliğin sunucuya gidişi sürerken satır kilitlenir.
  final _busy = <int>{};

  Future<void> _toggle(RosterEntry entry, {bool undo = false}) async {
    final recordId = entry.recordId;
    if (recordId == null || _busy.contains(recordId)) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final present = !(entry.present ?? false);
    setState(() => _busy.add(recordId));
    try {
      final updated = await ref
          .read(attendanceRepositoryProvider)
          .setPresent(recordId, present: present);
      ref
        ..invalidate(sessionRecordsProvider(widget.sessionId))
        ..invalidate(sectionSessionsProvider(widget.sectionId))
        ..invalidate(sectionStudentsProvider(widget.sectionId));
      if (undo) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              present ? l10n.markedPresent(updated.fullName) : l10n.markedAbsent(updated.fullName),
            ),
            action: SnackBarAction(label: l10n.undo, onPressed: () => _toggle(updated, undo: true)),
          ),
        );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.apiError(e))));
    } finally {
      if (mounted) setState(() => _busy.remove(recordId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final time = DateFormat.Hm(l10n.localeName);
    final session = ref
        .watch(sectionSessionsProvider(widget.sectionId))
        .value
        ?.where((s) => s.id == widget.sessionId)
        .firstOrNull;
    final roster = ref.watch(sessionRecordsProvider(widget.sessionId));
    final present = roster.value?.where((r) => r.present ?? false).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          session == null
              ? ''
              : DateFormat.yMMMEd(l10n.localeName).add_Hm().format(session.startedAt.toLocal()),
        ),
      ),
      body: AsyncView(
        value: roster,
        onRetry: () => ref.invalidate(sessionRecordsProvider(widget.sessionId)),
        data: (list) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                l10n.presentOf(present ?? 0, list.length),
                style: theme.textTheme.headlineSmall,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(l10n.tapToToggle, style: theme.textTheme.bodySmall),
            ),
            for (final r in list) _row(context, l10n, time, r),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, AppLocalizations l10n, DateFormat time, RosterEntry r) {
    final busy = r.recordId != null && _busy.contains(r.recordId);
    final (label, level) = switch (r.present) {
      true => (l10n.statPresent, AbsenceLevel.green),
      false => (l10n.statAbsent, AbsenceLevel.red),
      null => (l10n.notYet, null),
    };
    final color = level == null ? Theme.of(context).disabledColor : levelColor(context, level);
    final details = [
      ?r.studentNo,
      if (r.scannedAt != null) time.format(r.scannedAt!.toLocal()),
      if (r.editedByName != null) l10n.editedBy(r.editedByName!),
    ].join(' · ');
    return ListTile(
      enabled: r.recordId != null,
      leading: CircleAvatar(child: Text(r.firstName.characters.first)),
      title: Text(r.fullName),
      subtitle: details.isEmpty ? null : Text(details),
      trailing: busy
          ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
          : Chip(
              label: Text(label),
              labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
              side: BorderSide(color: color),
              avatar: Icon(
                r.present == null ? Icons.remove : (r.present! ? Icons.check : Icons.close),
                color: color,
                size: 18,
              ),
            ),
      onTap: r.recordId == null ? null : () => _toggle(r),
    );
  }
}
