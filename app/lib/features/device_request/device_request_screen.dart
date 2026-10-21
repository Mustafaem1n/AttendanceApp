import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../core/push/push_service.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/error_banner.dart';
import 'device_request_repository.dart';
import 'models.dart';

/// Cihaz uyuşmazlığı → talep formu → beklemede / onaylandı / reddedildi.
class DeviceRequestScreen extends ConsumerStatefulWidget {
  const DeviceRequestScreen({super.key, this.token, this.pollInterval = defaultPollInterval});

  static const defaultPollInterval = Duration(seconds: 30);

  /// Girişte gelen token; yoksa saklanan token kullanılır.
  final String? token;
  final Duration pollInterval;

  @override
  ConsumerState<DeviceRequestScreen> createState() => _DeviceRequestScreenState();
}

enum _View { loading, form, status, expired }

class _DeviceRequestScreenState extends ConsumerState<DeviceRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _message = TextEditingController();
  String? _token;
  MyDeviceRequest? _request;
  _View _view = _View.loading;
  bool _busy = false;
  String? _error;
  Timer? _poll;

  DeviceRequestRepository get _repo => ref.read(deviceRequestRepositoryProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _message.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    if (widget.token != null) await _repo.saveToken(widget.token!);
    _token = widget.token ?? await _repo.savedToken;
    if (_token == null) return _show(_View.expired);
    await _refresh();
  }

  void _show(_View view) {
    if (!mounted) return;
    setState(() => _view = view);
    _poll?.cancel();
    if (view == _View.status && _request?.status == DeviceRequestStatus.pending) {
      _poll = Timer.periodic(widget.pollInterval, (_) => _refresh(silent: true));
    }
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent) setState(() => _error = null);
    try {
      _request = await _repo.mine(_token!);
      if (_request == null) return _show(_View.form);
      if (_request!.status == DeviceRequestStatus.approved) await _repo.clearToken();
      _show(_View.status);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _repo.clearToken();
        return _show(_View.expired);
      }
      if (!silent || _view == _View.loading) {
        setState(() => _error = AppLocalizations.of(context).apiError(e));
        // Durum alınamadıysa en azından form gösterilir.
        if (_view == _View.loading) _show(_View.form);
      }
    }
  }

  Future<void> _send() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final fcm = await ref.read(pushServiceProvider).enable();
      _request = await _repo.send(_token!, _message.text.trim(), fcmToken: fcm);
      _token = await _repo.savedToken;
      _show(_View.status);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _repo.clearToken();
        return _show(_View.expired);
      }
      setState(() => _error = AppLocalizations.of(context).apiError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _editMessage() {
    _message.text = _request?.message ?? '';
    _show(_View.form);
  }

  Future<void> _toLogin() async {
    _poll?.cancel();
    if (_request?.status != DeviceRequestStatus.pending) await _repo.clearToken();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: l10n.backToLogin,
          onPressed: _toLogin,
        ),
        actions: [
          if (_view == _View.status && _request?.status == DeviceRequestStatus.pending)
            IconButton(icon: const Icon(Icons.refresh), tooltip: l10n.refresh, onPressed: _refresh),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: KeyedSubtree(
                  key: ValueKey((_view, _request?.status)),
                  child: switch (_view) {
                    _View.loading => const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    _View.form => _buildForm(l10n),
                    _View.status => _buildStatus(l10n, _request!),
                    _View.expired => _Message(
                      icon: Icons.timer_off_outlined,
                      title: l10n.deviceMismatchTitle,
                      body: l10n.deviceRequestExpired,
                      action: FilledButton(onPressed: _toLogin, child: Text(l10n.loginTitle)),
                    ),
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.phonelink_lock_rounded, size: 80, color: theme.colorScheme.error),
          const SizedBox(height: 16),
          Text(
            l10n.deviceMismatchTitle,
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(l10n.deviceMismatchBody, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            l10n.deviceMismatchReinstallHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
          TextFormField(
            controller: _message,
            maxLength: 300,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.deviceRequestMessageLabel,
              hintText: l10n.deviceRequestMessageHint,
              alignLabelWithHint: true,
            ),
            validator: (v) => (v == null || v.trim().isEmpty) ? l10n.validationRequired : null,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _send,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined),
            label: Text(l10n.deviceRequestSend),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatus(AppLocalizations l10n, MyDeviceRequest request) {
    final scheme = Theme.of(context).colorScheme;
    final date = DateFormat.yMMMd(l10n.localeName).add_Hm().format(request.createdAt);
    final details = Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.deviceRequestYourMessage, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(request.message),
            const SizedBox(height: 12),
            Text(
              '${l10n.newDevice}: ${request.newDevice?.label ?? '-'}\n'
              '${l10n.deviceRequestSentAt(date)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );

    return switch (request.status) {
      DeviceRequestStatus.pending => _Message(
        icon: Icons.hourglass_top_rounded,
        color: scheme.tertiary,
        title: l10n.deviceRequestPendingTitle,
        body: l10n.deviceRequestPendingBody,
        details: details,
        error: _error,
        action: OutlinedButton.icon(
          onPressed: _editMessage,
          icon: const Icon(Icons.edit_outlined),
          label: Text(l10n.deviceRequestEditMessage),
        ),
      ),
      DeviceRequestStatus.approved => _Message(
        icon: Icons.check_circle_rounded,
        color: Colors.green,
        title: l10n.deviceRequestApprovedTitle,
        body: l10n.deviceRequestApprovedBody,
        action: FilledButton(
          onPressed: _toLogin,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(l10n.loginTitle),
        ),
      ),
      DeviceRequestStatus.rejected => _Message(
        icon: Icons.cancel_rounded,
        color: scheme.error,
        title: l10n.deviceRequestRejectedTitle,
        body: l10n.deviceRequestRejectedBody,
        details: details,
        action: FilledButton.icon(
          onPressed: _editMessage,
          icon: const Icon(Icons.send_outlined),
          label: Text(l10n.deviceRequestSendAgain),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        ),
      ),
    };
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.color,
    this.details,
    this.action,
    this.error,
  });

  final IconData icon;
  final Color? color;
  final String title;
  final String body;
  final Widget? details;
  final Widget? action;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(icon, size: 80, color: color ?? theme.colorScheme.primary),
        const SizedBox(height: 16),
        Text(title, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(body, textAlign: TextAlign.center),
        if (error != null) ...[const SizedBox(height: 16), ErrorBanner(error!)],
        if (details != null) ...[const SizedBox(height: 24), details!],
        if (action != null) ...[const SizedBox(height: 24), action!],
      ],
    );
  }
}
