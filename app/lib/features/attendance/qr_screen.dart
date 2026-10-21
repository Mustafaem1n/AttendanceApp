import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/api_error.dart';
import '../../core/clock.dart';
import '../../core/error_messages.dart';
import '../../core/fullscreen/fullscreen.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/schedule/format.dart';
import 'attendance_repository.dart';
import 'models.dart';
import 'qr_token.dart';

/// Öğretmenin QR ekranı (FR-53). QR, sunucuya sorulmadan yerelde üretilir.
class QrScreen extends ConsumerStatefulWidget {
  const QrScreen({super.key, required this.sessionId});

  static const tick = Duration(milliseconds: 100);
  static const reconnectDelay = Duration(seconds: 3);
  static const wideBreakpoint = 900.0;

  final int sessionId;

  @override
  ConsumerState<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends ConsumerState<QrScreen> {
  SessionDetail? _detail;
  Object? _loadError;
  Uint8List? _secret;
  List<Participant> _participants = const [];
  int _present = 0;
  int _total = 0;
  bool _open = true;

  /// Sunucu saati - yerel saat (§5.1 madde 4).
  Duration _offset = Duration.zero;
  final _now = ValueNotifier<DateTime>(DateTime.now());
  final _period = ValueNotifier<int>(0);
  Timer? _ticker;

  StreamSubscription<Map<String, dynamic>>? _feed;
  Timer? _reconnect;
  bool _live = true;

  bool _projection = false;
  bool _closing = false;

  AttendanceRepository get _repo => ref.read(attendanceRepositoryProvider);
  DateTime Function() get _clock => ref.read(clockProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _reconnect?.cancel();
    unawaited(_feed?.cancel());
    _now.dispose();
    _period.dispose();
    unawaited(_setAwake(false));
    if (_projection) unawaited(exitFullscreen());
    super.dispose();
  }

  Future<void> _setAwake(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } on Object {
      // Desteklenmeyen platform / testler
    }
  }

  Future<void> _load() async {
    try {
      _apply(await _repo.get(widget.sessionId));
      if (_open) {
        _ticker = Timer.periodic(QrScreen.tick, (_) => _onTick());
        _onTick();
        _connect();
        unawaited(_setAwake(true));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  void _apply(SessionDetail d) {
    if (!mounted) return;
    setState(() {
      _detail = d;
      _offset = d.serverTime.difference(_clock());
      _secret = d.secret == null ? null : QrToken.decodeSecret(d.secret!);
      _participants = d.participants;
      _present = d.summary.presentCount;
      _total = d.summary.totalCount;
      _open = d.summary.isOpen && d.secret != null;
    });
  }

  DateTime _serverNow() => _clock().add(_offset);

  void _onTick() {
    final now = _serverNow();
    _now.value = now;
    _period.value = QrToken.periodAt(now.millisecondsSinceEpoch / 1000);
    // Süre bitti → kapat (sunucudaki görev de kapatır; bu daha hızlı ve idempotent)
    if (_open && !_closing && !now.isBefore(_detail!.summary.endsAt)) unawaited(_close());
  }

  // --- Canlı akış ---------------------------------------------------------------------

  void _connect() {
    unawaited(_feed?.cancel());
    _feed = ref
        .read(sessionFeedProvider)(widget.sessionId)
        .listen(_onEvent, onError: (_) => _onDisconnect(), onDone: _onDisconnect);
  }

  void _onEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    setState(() {
      _live = true;
      _present = event['present_count'] as int? ?? _present;
      _total = event['total_count'] as int? ?? _total;
      switch (event['type']) {
        case 'snapshot':
          _participants = [
            for (final p in event['participants'] as List<dynamic>)
              Participant.fromJson(p as Map<String, dynamic>),
          ];
        case 'scan':
          final p = Participant.fromJson(event['participant'] as Map<String, dynamic>);
          if (_participants.every((e) => e.studentId != p.studentId)) {
            _participants = [p, ..._participants];
          }
        case 'closed':
          _finished();
      }
    });
  }

  void _onDisconnect() {
    if (!mounted || !_open) return;
    setState(() => _live = false);
    _reconnect?.cancel();
    _reconnect = Timer(QrScreen.reconnectDelay, () async {
      try {
        // Detay isteği access token'ı da yeniler; kaçırılan katılımlar buradan gelir.
        _apply(await _repo.get(widget.sessionId));
        if (_open) _connect();
      } on ApiException {
        _onDisconnect();
      }
    });
  }

  // --- Kapatma ------------------------------------------------------------------------

  void _finished() {
    _open = false;
    _ticker?.cancel();
    _reconnect?.cancel();
    unawaited(_feed?.cancel());
    unawaited(_setAwake(false));
    if (_projection) {
      _projection = false;
      unawaited(exitFullscreen());
    }
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    try {
      final d = await _repo.close(widget.sessionId);
      _apply(d);
      if (mounted) setState(_finished);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, AppLocalizations.of(context).apiError(e));
    } finally {
      _closing = false;
    }
  }

  Future<void> _confirmFinish() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDialog(
      context,
      title: l10n.finishConfirmTitle,
      body: l10n.finishConfirmBody,
      confirmLabel: l10n.finish,
    );
    if (ok) await _close();
  }

  Future<void> _toggleProjection() async {
    setState(() => _projection = !_projection);
    await (_projection ? enterFullscreen() : exitFullscreen());
  }

  // --- Görünüm ------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final d = _detail;
    if (d == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _loadError == null
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: Text(
                  _loadError is ApiException
                      ? l10n.apiError(_loadError! as ApiException)
                      : l10n.errorUnknown,
                ),
              ),
      );
    }
    final title = '${d.summary.courseCode} – ${sectionLabel(l10n, d.summary.sectionName)}';

    if (!_open) return _ClosedSummary(title: title, present: _present, total: _total);

    if (_projection) {
      return CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): _toggleProjection},
        child: Focus(
          autofocus: true,
          child: Scaffold(
            body: SafeArea(
              child: Stack(
                children: [
                  Positioned.fill(child: _qrPanel(context, l10n, d, projection: true)),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton(
                      icon: const Icon(Icons.fullscreen_exit),
                      tooltip: l10n.exitProjection,
                      onPressed: _toggleProjection,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            icon: const Icon(Icons.fullscreen),
            tooltip: l10n.projection,
            onPressed: _toggleProjection,
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final list = _ParticipantList(participants: _participants);
            if (constraints.maxWidth >= QrScreen.wideBreakpoint) {
              return Row(
                children: [
                  Expanded(child: _qrPanel(context, l10n, d)),
                  const VerticalDivider(width: 1),
                  SizedBox(width: 340, child: list),
                ],
              );
            }
            return Column(
              children: [
                _qrPanel(context, l10n, d),
                const Divider(height: 1),
                Expanded(child: list),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _qrPanel(
    BuildContext context,
    AppLocalizations l10n,
    SessionDetail d, {
    bool projection = false,
  }) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxSide = projection ? 900.0 : 420.0;
        final reserved = projection ? 140.0 : 0.0;
        final side = [
          constraints.maxWidth - 32,
          if (constraints.hasBoundedHeight) constraints.maxHeight - reserved,
          maxSide,
        ].reduce((a, b) => a < b ? a : b).clamp(160.0, maxSide);

        final content = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_live)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  l10n.liveDisconnected,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            SizedBox.square(
              dimension: side,
              child: _RotatingQr(
                secret: _secret!,
                sessionId: d.summary.id,
                period: _period,
                now: _now,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.presentOf(_present, _total),
              style: (projection ? theme.textTheme.displaySmall : theme.textTheme.headlineMedium)
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            ValueListenableBuilder(
              valueListenable: _now,
              builder: (context, now, _) => Text(
                l10n.remaining(_formatRemaining(d.summary.endsAt.difference(now))),
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (!projection) ...[
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: _closing ? null : _confirmFinish,
                icon: const Icon(Icons.stop_circle_outlined),
                label: Text(l10n.finish),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
        return projection
            ? Center(child: content)
            : SingleChildScrollView(
                padding: const EdgeInsets.only(top: 16),
                child: Center(child: content),
              );
      },
    );
  }

  static String _formatRemaining(Duration d) {
    final s = d.isNegative ? 0 : d.inSeconds;
    final mm = ((s ~/ 60) % 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return s >= 3600 ? '${s ~/ 3600}:$mm:$ss' : '$mm:$ss';
  }
}

/// 10 sn'de bir değişen QR + periyodun kalanını gösteren halka.
class _RotatingQr extends StatelessWidget {
  const _RotatingQr({
    required this.secret,
    required this.sessionId,
    required this.period,
    required this.now,
  });

  final Uint8List secret;
  final int sessionId;
  final ValueNotifier<int> period;
  final ValueNotifier<DateTime> now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth;
        return Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.square(
              dimension: side,
              child: ValueListenableBuilder(
                valueListenable: now,
                builder: (context, t, _) {
                  final intoPeriod =
                      (t.millisecondsSinceEpoch % (QrToken.periodSeconds * 1000)) /
                      (QrToken.periodSeconds * 1000);
                  return CircularProgressIndicator(
                    value: 1 - intoPeriod,
                    strokeWidth: side * 0.025,
                    backgroundColor: scheme.surfaceContainerHighest,
                    strokeCap: StrokeCap.round,
                  );
                },
              ),
            ),
            // Çemberin içine sığan kare (√2 ≈ 1.414) ve biraz pay
            SizedBox.square(
              dimension: side * 0.66,
              child: ValueListenableBuilder(
                valueListenable: period,
                builder: (context, p, _) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween(begin: 0.96, end: 1.0).animate(animation),
                      child: child,
                    ),
                  ),
                  child: QrPayloadView(
                    key: ValueKey(p),
                    payload: QrToken.build(secret, sessionId, p * QrToken.periodSeconds * 1.0),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// QR her temada beyaz zemin üzerinde siyahtır (okunabilirlik).
class QrPayloadView extends StatelessWidget {
  const QrPayloadView({super.key, required this.payload});

  final String payload;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      padding: const EdgeInsets.all(12),
      child: QrImageView(
        data: payload,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        backgroundColor: Colors.white,
        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Colors.black,
        ),
        padding: EdgeInsets.zero,
      ),
    );
  }
}

class _ParticipantList extends StatelessWidget {
  const _ParticipantList({required this.participants});

  final List<Participant> participants;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final time = DateFormat.Hms(l10n.localeName);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            '${l10n.participantsTitle} (${participants.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        Expanded(
          child: participants.isEmpty
              ? Center(child: Text(l10n.noParticipantsYet))
              : ListView.builder(
                  itemCount: participants.length,
                  itemBuilder: (context, i) {
                    final p = participants[i];
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(child: Text(p.firstName.characters.first)),
                      title: Text(p.fullName),
                      subtitle: p.studentNo == null ? null : Text(p.studentNo!),
                      trailing: p.scannedAt == null
                          ? null
                          : Text(time.format(p.scannedAt!.toLocal())),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ClosedSummary extends StatelessWidget {
  const _ClosedSummary({required this.title, required this.present, required this.total});

  final String title;
  final int present;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.task_alt_rounded, size: 88, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text(l10n.sessionClosedTitle, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                l10n.sessionClosedSummary(present, total - present),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(onPressed: () => context.go('/teacher'), child: Text(l10n.backToHome)),
            ],
          ),
        ),
      ),
    );
  }
}
