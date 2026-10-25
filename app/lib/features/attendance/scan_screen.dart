import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../core/feedback.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/schedule/format.dart';
import 'attendance_repository.dart';
import '../courses/join_code.dart';
import '../student/student_repository.dart';
import 'qr_token.dart';
import 'scanner_view.dart';

enum _Outcome { success, info, failure }

class _Result {
  const _Result(this.outcome, this.title, [this.detail]);

  final _Outcome outcome;
  final String title;
  final String? detail;
}

/// Öğrenci QR tarayıcı + sonuç overlay'i (FR-60 … FR-63).
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  static const successHold = Duration(milliseconds: 2500);

  /// Aynı geçersiz QR kamerada durdukça tekrar tekrar gönderilmesin.
  static const repeatGuard = Duration(seconds: 3);

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  bool _busy = false;
  _Result? _result;
  String? _lastRaw;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _leave;

  @override
  void dispose() {
    _leave?.cancel();
    super.dispose();
  }

  Future<void> _onCode(String raw) async {
    if (_busy || _result != null) return;
    final now = DateTime.now();
    if (raw == _lastRaw && now.difference(_lastAt) < ScanScreen.repeatGuard) return;
    _lastRaw = raw;
    _lastAt = now;

    final l10n = AppLocalizations.of(context);
    final feedback = ref.read(scanFeedbackProvider);
    if (!QrToken.looksLikePayload(raw)) {
      unawaited(feedback.failure());
      // Derse katılım QR'ı yanlışlıkla yoklama tarayıcısında okutuldu
      final message = JoinCode.looksLikeJoin(raw) ? l10n.joinQrInAttendance : l10n.errorQrInvalid;
      setState(() => _result = _Result(_Outcome.failure, message));
      return;
    }

    setState(() => _busy = true);
    try {
      final r = await ref.read(attendanceRepositoryProvider).scan(raw);
      unawaited(feedback.success());
      ref.invalidate(activeSessionProvider);
      if (r.enrolled) invalidateStudentCourses(ref);
      if (!mounted) return;
      final course = '${r.courseCode} – ${sectionLabel(l10n, r.sectionName)}';
      setState(
        () => _result = _Result(
          _Outcome.success,
          r.enrolled ? l10n.scanEnrolledSuccess(course) : l10n.scanSuccess(course),
          [
            r.courseName,
            if (r.backfilledAbsences > 0) l10n.scanBackfilledAbsences(r.backfilledAbsences),
          ].join('\n'),
        ),
      );
      _leave = Timer(ScanScreen.successHold, _exit);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'ALREADY_MARKED') {
        unawaited(feedback.success());
        setState(() => _result = _Result(_Outcome.info, l10n.errorAlreadyMarked));
      } else {
        unawaited(feedback.failure());
        final message = e.code == 'DEVICE_MISMATCH' ? l10n.errorScanDevice : l10n.apiError(e);
        setState(() => _result = _Result(_Outcome.failure, message));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _exit() {
    if (mounted) context.pop();
  }

  void _retry() => setState(() {
    _result = null;
    _lastRaw = null; // aynı QR'ı tekrar okutabilsin (ör. yeni periyot)
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(l10n.scanTitle),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ref.watch(scannerViewProvider)(_onCode),
          if (_busy) const Center(child: CircularProgressIndicator()),
          if (_result != null) _ResultOverlay(result: _result!, onRetry: _retry, onClose: _exit),
        ],
      ),
    );
  }
}

class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({required this.result, required this.onRetry, required this.onClose});

  final _Result result;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (color, icon) = switch (result.outcome) {
      _Outcome.success => (const Color(0xFF1B8A3A), Icons.check_circle_rounded),
      _Outcome.info => (const Color(0xFFB26A00), Icons.info_rounded),
      _Outcome.failure => (const Color(0xFFC62828), Icons.cancel_rounded),
    };
    return ColoredBox(
      color: color.withValues(alpha: 0.94),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Lottie yerine yerleşik "zıplayan" ikon animasyonu
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.elasticOut,
                  builder: (context, v, child) => Transform.scale(scale: v, child: child),
                  child: Icon(icon, color: Colors.white, size: 120),
                ),
                const SizedBox(height: 24),
                Text(
                  result.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (result.detail != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    result.detail!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                ],
                const SizedBox(height: 32),
                if (result.outcome == _Outcome.failure)
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: Text(l10n.scanAgain),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: color,
                    ),
                  ),
                if (result.outcome != _Outcome.success)
                  TextButton(
                    onPressed: onClose,
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    child: Text(l10n.backToHome),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
