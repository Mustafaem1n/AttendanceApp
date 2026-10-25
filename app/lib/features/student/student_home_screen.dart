import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/reminders.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/home_scaffold.dart';
import '../../shared/schedule/format.dart';
import '../../shared/section_header.dart';
import '../absence/models.dart';
import '../attendance/attendance_repository.dart';
import '../attendance/models.dart';
import '../courses/models.dart';
import 'my_course_card.dart';
import 'student_repository.dart';

/// Öğrenci ana sayfası: açık yoklama şeridi + "Yoklamaya Katıl", şu anki / sıradaki ders,
/// devamsızlık uyarıları ve Derslerim. Haftalık program "Ders programım" sekmesindedir.
class StudentHomeScreen extends ConsumerStatefulWidget {
  const StudentHomeScreen({super.key});

  /// Uygulama açıkken açık yoklama kontrolü (push kurulu olmasa da yoklama hemen fark edilir).
  static const pollInterval = Duration(seconds: 5);

  @override
  ConsumerState<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends ConsumerState<StudentHomeScreen> with WidgetsBindingObserver {
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(
      StudentHomeScreen.pollInterval,
      (_) => ref.invalidate(activeSessionProvider),
    );
  }

  /// Arka planda sorgulama yapılmaz; uygulamaya dönülünce hemen kontrol edilir.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(activeSessionProvider);
      _startPolling();
    } else if (state == AppLifecycleState.paused) {
      _poll?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final courses = ref.watch(myAttendanceProvider);
    final active = ref.watch(activeSessionProvider).value;
    final canJoin = active != null && !active.alreadyMarked;

    // Yoklama yeni açıldıysa (şerit belirdiğinde) hafif titreşim
    ref.listen(activeSessionProvider, (previous, next) {
      final was = previous?.value, now = next.value;
      if (now != null && !now.alreadyMarked && was?.sessionId != now.sessionId) {
        unawaited(HapticFeedback.mediumImpact());
      }
    });
    // Ders programı değişince hatırlatıcıları yeniden kur (tercih açıksa)
    ref.listen(myScheduleProvider, (_, next) {
      if (next.hasValue) unawaited(syncReminders(ref, next.value, context));
    });

    final addCourse = TextButton.icon(
      onPressed: () => context.push('/student/add-course'),
      icon: const Icon(Icons.add),
      label: Text(l10n.addCourse),
    );

    return HomeScaffold(
      showSettings: false,
      primary: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: canJoin ? _ActiveSessionBanner(session: active) : const SizedBox.shrink(),
          ),
          PrimaryHomeButton(
            icon: Icons.qr_code_scanner_rounded,
            label: l10n.joinAttendance,
            onPressed: canJoin ? () => context.push('/student/scan') : null,
            caption: switch (active) {
              null => l10n.noOpenSession,
              _ when active.alreadyMarked => l10n.alreadyJoinedCaption,
              _ => null, // şerit zaten söylüyor
            },
          ),
        ],
      ),
      actions: [
        QuickAction(
          icon: Icons.insights_outlined,
          label: l10n.attendanceSummaryTitle,
          onTap: () => context.push('/student/attendance'),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () {
          ref
            ..invalidate(activeSessionProvider)
            ..invalidate(myScheduleProvider);
          return ref.refresh(myAttendanceProvider.future);
        },
        child: AsyncView(
          value: courses,
          onRetry: () => ref.invalidate(myAttendanceProvider),
          skeleton: const SkeletonCards(),
          data: (list) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              const _NowNextCard(),
              for (final c in list)
                if (_RiskCard.applies(c.summary)) _RiskCard(course: c),
              SectionHeader(title: l10n.myCourses, action: addCourse),
              if (list.isEmpty)
                EmptyState(
                  icon: Icons.menu_book_outlined,
                  message: l10n.noCoursesStudent,
                  action: EmptyState.button(
                    icon: Icons.add,
                    label: l10n.addCourse,
                    onPressed: () => context.push('/student/add-course'),
                  ),
                ),
              for (final c in list)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: MyCourseCard(c)),
            ],
          ),
        ),
      ),
    );
  }
}

/// "MAT101 yoklaması açık · Şimdi katıl": yoklama açıldığında belirir.
class _ActiveSessionBanner extends StatelessWidget {
  const _ActiveSessionBanner({required this.session});

  final ActiveSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/student/scan'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                const _PulsingDot(),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.activeSessionBanner(session.courseCode),
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(color: scheme.onPrimaryContainer),
                  ),
                ),
                Text(
                  l10n.joinNow,
                  style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
                ),
                Icon(Icons.chevron_right, color: scheme.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot> with SingleTickerProviderStateMixin {
  // Birkaç nabız atıp durur: dikkat çekmeye yeter, pili ve testleri yormaz.
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
    value: 1,
  )..repeat(reverse: true, count: 6);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.35, end: 1.0).animate(_controller),
    child: Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        shape: BoxShape.circle,
      ),
    ),
  );
}

/// Şu an sürmekte olan ya da sıradaki ders (bugün yoksa sonraki gün).
class _NowNextCard extends ConsumerWidget {
  const _NowNextCard();

  static int _min(TimeOfDay t) => t.hour * 60 + t.minute;

  static String _duration(AppLocalizations l10n, int minutes) {
    final h = minutes ~/ 60, m = minutes % 60;
    return h > 0 ? l10n.durationHM(h, m) : l10n.durationM(m);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final entries = ref.watch(myScheduleProvider).value;
    if (entries == null || entries.isEmpty) return const SizedBox.shrink();
    final now = ref.watch(clockProvider)();
    final today = todayWeekday(now);
    final minutes = now.hour * 60 + now.minute;
    List<ScheduleEntry> on(int weekday) =>
        entries.where((e) => e.slot.weekday == weekday).toList()
          ..sort((a, b) => _min(a.slot.start).compareTo(_min(b.slot.start)));

    ScheduleEntry? entry;
    String? label, trailing;
    var current = false;
    for (final e in on(today)) {
      if (_min(e.slot.start) <= minutes && minutes < _min(e.slot.end)) {
        entry = e;
        current = true;
        label = l10n.classNow;
        trailing = l10n.minutesLeft(_duration(l10n, _min(e.slot.end) - minutes));
        break;
      }
      if (_min(e.slot.start) > minutes) {
        entry = e;
        label = l10n.classNext;
        trailing = l10n.startsIn(_duration(l10n, _min(e.slot.start) - minutes));
        break;
      }
    }
    if (entry == null) {
      for (var d = 1; d <= 7 && entry == null; d++) {
        final day = (today + d) % 7;
        final list = on(day);
        if (list.isNotEmpty) {
          entry = list.first;
          label = d == 1 ? l10n.classTomorrow : weekdayName(l10n, day);
        }
      }
    }
    if (entry == null) return const SizedBox.shrink();
    final e = entry;
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: current ? scheme.primaryContainer : null,
        child: InkWell(
          onTap: () => context.push('/student/courses/${e.courseId}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 48,
                  decoration: BoxDecoration(
                    color: courseColor(context, e.courseId),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label!,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text('${e.courseCode} · ${e.courseName}', style: theme.textTheme.titleMedium),
                      Text(
                        [timeRange(e.slot), e.classroom].nonNulls.join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (trailing != null)
                  Text(
                    trailing,
                    style: theme.textTheme.labelLarge?.copyWith(color: scheme.primary),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Devamsızlık hakkı 1 kalan / biten / aşılan ders için uyarı.
class _RiskCard extends StatelessWidget {
  const _RiskCard({required this.course});

  final MyCourseAttendance course;

  static bool applies(AbsenceSummary s) => s.remaining != null && s.remaining! <= 1 && s.absent > 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final remaining = course.summary.remaining!;
    final red = remaining <= 0;
    final bg = red ? theme.colorScheme.errorContainer : const Color(0xFFFFF4D6);
    final fg = red ? theme.colorScheme.onErrorContainer : const Color(0xFF7A4F00);
    final title = switch (remaining) {
      1 => l10n.riskOneLeft(course.courseCode),
      0 => l10n.riskExhausted(course.courseCode),
      _ => l10n.riskOver(course.courseCode, -remaining),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/student/courses/${course.courseId}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(red ? Icons.error_outline : Icons.warning_amber_rounded, color: fg),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall?.copyWith(color: fg)),
                      Text(l10n.riskHint, style: theme.textTheme.bodySmall?.copyWith(color: fg)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: fg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
