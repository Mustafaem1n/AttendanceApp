import 'dart:async';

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
import 'student_repository.dart';

/// Ders kodu ara → şube seç → katıl (FR-31, FR-32).
class AddCourseScreen extends ConsumerStatefulWidget {
  const AddCourseScreen({super.key});

  static const debounce = Duration(milliseconds: 400);

  @override
  ConsumerState<AddCourseScreen> createState() => _AddCourseScreenState();
}

class _AddCourseScreenState extends ConsumerState<AddCourseScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  int? _joining;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(AddCourseScreen.debounce, () {
      if (mounted) setState(() => _query = value);
    });
  }

  Future<void> _join(SearchResult course, Section section) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDialog(
      context,
      title: l10n.join,
      body:
          '${l10n.joinConfirm('${course.code} · ${sectionLabel(l10n, section.name)}')}\n\n'
          '${section.slots.map((s) => slotText(l10n, s)).join('\n')}',
      confirmLabel: l10n.join,
    );
    if (!ok || !mounted) return;
    setState(() => _joining = section.id);
    try {
      await ref.read(studentRepositoryProvider).enroll(section.id);
      invalidateStudentCourses(ref);
      if (mounted) showSnack(context, l10n.joinedSnack);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, l10n.apiError(e));
      invalidateStudentCourses(ref);
    } finally {
      if (mounted) setState(() => _joining = null);
    }
  }

  /// Öğretmenin gösterdiği katılım QR'ı → o dersi bul → şubeye katılma onayı.
  Future<void> _scanJoinCode() async {
    final l10n = AppLocalizations.of(context);
    final code = await context.push<({int sectionId, String courseCode})>('/student/join-scan');
    if (code == null || !mounted) return;
    _search.text = code.courseCode;
    setState(() => _query = code.courseCode);
    try {
      final results = await ref.read(courseSearchProvider(code.courseCode).future);
      for (final course in results) {
        for (final section in course.sections) {
          if (section.id == code.sectionId) {
            if (mounted) await _join(course, section);
            return;
          }
        }
      }
      if (mounted) showSnack(context, l10n.joinQrNotFound);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, l10n.apiError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ready = _query.length >= 2;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.addCourse)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _search,
              autofocus: true,
              inputFormatters: [CourseCodeFormatter()],
              decoration: InputDecoration(
                hintText: l10n.searchCourseHint,
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: _onChanged,
              onSubmitted: (v) => setState(() => _query = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _scanJoinCode,
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: Text(l10n.joinWithQr),
              ),
            ),
          ),
          Expanded(
            child: !ready
                ? EmptyState(icon: Icons.search, message: l10n.searchMinChars)
                : AsyncView(
                    value: ref.watch(courseSearchProvider(_query)),
                    onRetry: () => ref.invalidate(courseSearchProvider(_query)),
                    data: (results) => results.isEmpty
                        ? EmptyState(icon: Icons.search_off, message: l10n.searchNoResults)
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            itemCount: results.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 12),
                            itemBuilder: (context, i) => _ResultCard(
                              result: results[i],
                              joiningSectionId: _joining,
                              onJoin: (s) => _join(results[i], s),
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.joiningSectionId, required this.onJoin});

  final SearchResult result;
  final int? joiningSectionId;
  final ValueChanged<Section> onJoin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final enrolledElsewhere = result.enrolledSectionId != null;
    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${result.code} · ${result.name}', style: theme.textTheme.titleMedium),
            Text(result.teacherName, style: theme.textTheme.bodySmall),
            if (enrolledElsewhere &&
                result.sections.every((s) => s.id != result.enrolledSectionId)) ...[
              const SizedBox(height: 8),
              Text(l10n.otherSectionEnrolled, style: theme.textTheme.bodySmall),
            ],
            const Divider(height: 24),
            for (final s in result.sections)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [sectionLabel(l10n, s.name), ?s.classroom].join(' · '),
                            style: theme.textTheme.titleSmall,
                          ),
                          for (final slot in s.slots) Text(slotText(l10n, slot)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (s.isEnrolled)
                      Chip(avatar: const Icon(Icons.check, size: 18), label: Text(l10n.joined))
                    else
                      FilledButton.tonal(
                        // Aynı derste tek şube (FR-32)
                        onPressed: enrolledElsewhere || joiningSectionId != null
                            ? null
                            : () => onJoin(s),
                        child: joiningSectionId == s.id
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(l10n.join),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
