import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/error_banner.dart';
import '../../shared/schedule/format.dart';
import '../teacher/courses_repository.dart';
import 'attendance_repository.dart';
import 'models.dart';

/// "Yoklama Al": otomatik tespit edilen ders → [Değiştir] → süre → [Başlat] (FR-50, FR-51).
class StartSessionScreen extends ConsumerStatefulWidget {
  const StartSessionScreen({super.key});

  static const presets = [5, 10, 15, 20];

  @override
  ConsumerState<StartSessionScreen> createState() => _StartSessionScreenState();
}

class _StartSessionScreenState extends ConsumerState<StartSessionScreen> {
  SessionCandidate? _selected;
  bool _picking = false;
  int _duration = 10;
  bool _starting = false;
  String? _error;

  Future<void> _customDuration() async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: '$_duration');
    final formKey = GlobalKey<FormState>();
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.customDurationTitle),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) {
              final n = int.tryParse(v ?? '');
              return n == null || n < 1 || n > 180 ? l10n.validationDuration : null;
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, int.parse(controller.text));
              }
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null) setState(() => _duration = value);
  }

  Future<void> _start() async {
    final candidate = _selected;
    if (candidate == null || _starting) return;
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final session = await ref
          .read(attendanceRepositoryProvider)
          .start(candidate.sectionId, _duration);
      if (mounted) context.pushReplacement('/teacher/sessions/${session.summary.id}');
    } on ApiException catch (e) {
      if (!mounted) return;
      final openId = e.details['session_id'];
      if (e.code == 'SESSION_ALREADY_OPEN' && openId is int) {
        context.pushReplacement('/teacher/sessions/$openId');
        return;
      }
      setState(() => _error = AppLocalizations.of(context).apiError(e));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final suggest = ref.watch(suggestProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.startAttendanceTitle)),
      body: AsyncView(
        value: suggest,
        onRetry: () => ref.invalidate(suggestProvider),
        data: (result) {
          // Tek eşleşme varsa otomatik seçilir (FR-50)
          if (_selected == null && !_picking && result.matches.length == 1) {
            _selected = result.matches.single;
          }
          final picking = _picking || _selected == null;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final open in result.openSessions) _OpenSessionCard(open),
                      if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
                      if (picking)
                        _SectionPicker(
                          matches: result.matches,
                          onPick: (c) => setState(() {
                            _selected = c;
                            _picking = false;
                          }),
                        )
                      else ...[
                        Text(l10n.detectedCourse, style: Theme.of(context).textTheme.labelLarge),
                        const SizedBox(height: 8),
                        _CandidateCard(
                          candidate: _selected!,
                          onChange: () => setState(() => _picking = true),
                        ),
                        const SizedBox(height: 24),
                        Text(l10n.durationQuestion, style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final m in StartSessionScreen.presets)
                              ChoiceChip(
                                label: Text(l10n.minutesShort(m)),
                                selected: _duration == m,
                                onSelected: (_) => setState(() => _duration = m),
                              ),
                            ChoiceChip(
                              label: Text(
                                StartSessionScreen.presets.contains(_duration)
                                    ? l10n.custom
                                    : '${l10n.custom}: ${l10n.minutesShort(_duration)}',
                              ),
                              selected: !StartSessionScreen.presets.contains(_duration),
                              onSelected: (_) => _customDuration(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        FilledButton.icon(
                          onPressed: _starting ? null : _start,
                          icon: const Icon(Icons.qr_code_2_rounded),
                          label: Text(l10n.start),
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OpenSessionCard extends StatelessWidget {
  const _OpenSessionCard(this.session);

  final SessionSummary session;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card.filled(
      color: Theme.of(context).colorScheme.tertiaryContainer,
      margin: const EdgeInsets.only(bottom: 16),
      child: ListTile(
        leading: const Icon(Icons.qr_code_2_rounded),
        title: Text(l10n.openSessionExists),
        subtitle: Text(
          '${session.courseCode} ${sectionLabel(l10n, session.sectionName)} · '
          '${l10n.presentOf(session.presentCount, session.totalCount)}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.pushReplacement('/teacher/sessions/${session.id}'),
      ),
    );
  }
}

class _CandidateCard extends StatelessWidget {
  const _CandidateCard({required this.candidate, required this.onChange});

  final SessionCandidate candidate;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = candidate;
    return Card.filled(
      color: courseColor(context, c.courseId),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${c.courseCode} – ${sectionLabel(l10n, c.sectionName)}',
                    style: theme.textTheme.titleLarge,
                  ),
                  Text(c.courseName),
                  if (c.slot != null || c.classroom != null)
                    Text(
                      [if (c.slot != null) slotText(l10n, c.slot!), ?c.classroom].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            TextButton(onPressed: onChange, child: Text(l10n.change)),
          ],
        ),
      ),
    );
  }
}

/// Eşleşme yoksa / birden fazlaysa / öğretmen değiştirmek isterse şube seçimi.
class _SectionPicker extends ConsumerWidget {
  const _SectionPicker({required this.matches, required this.onPick});

  final List<SessionCandidate> matches;
  final ValueChanged<SessionCandidate> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final courses = ref.watch(teacherCoursesProvider);
    final matchIds = {for (final m in matches) m.sectionId};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          matches.length > 1 ? l10n.multipleMatchHint : l10n.noMatchHint,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        for (final m in matches)
          Card.outlined(
            child: ListTile(
              leading: const Icon(Icons.star_outline),
              title: Text('${m.courseCode} – ${sectionLabel(l10n, m.sectionName)}'),
              subtitle: Text(m.slot == null ? m.courseName : slotText(l10n, m.slot!)),
              onTap: () => onPick(m),
            ),
          ),
        AsyncView(
          value: courses,
          onRetry: () => ref.invalidate(teacherCoursesProvider),
          data: (list) => Column(
            children: [
              for (final course in list)
                for (final section in course.sections)
                  if (!section.isArchived && !matchIds.contains(section.id))
                    Card.outlined(
                      child: ListTile(
                        title: Text('${course.code} – ${sectionLabel(l10n, section.name)}'),
                        subtitle: Text(
                          [course.name, ...section.slots.map((s) => slotText(l10n, s))].join(' · '),
                        ),
                        onTap: () => onPick(SessionCandidate.fromSection(course, section)),
                      ),
                    ),
            ],
          ),
        ),
      ],
    );
  }
}
