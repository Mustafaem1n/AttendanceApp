import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/appearance_settings.dart';
import '../../shared/async_view.dart';
import '../../shared/error_banner.dart';
import '../auth/auth_controller.dart';
import '../device_request/models.dart';
import 'profile_repository.dart';

/// Öğrenci, bağlı olduğu cihazdan cihaz değiştirme izni ister. Öğretmen onaylarsa
/// bu cihazdan çıkış yapıp yeni cihazında bir kez giriş yapabilir.
class DeviceTransferScreen extends ConsumerStatefulWidget {
  const DeviceTransferScreen({super.key});

  @override
  ConsumerState<DeviceTransferScreen> createState() => _DeviceTransferScreenState();
}

class _DeviceTransferScreenState extends ConsumerState<DeviceTransferScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Her açılışta güncel durum (öğretmen bu arada karar vermiş olabilir)
    Future.microtask(() => ref.invalidate(myTransferProvider));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending || !_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(profileRepositoryProvider).requestTransfer(_reason.text.trim());
      ref.invalidate(myTransferProvider);
      _reason.clear();
      if (mounted) showSnack(context, l10n.deviceTransferSent);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = l10n.apiError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final transfer = ref.watch(myTransferProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.deviceTransferTitle)),
      body: AsyncView<MyDeviceRequest?>(
        value: transfer,
        onRetry: () => ref.invalidate(myTransferProvider),
        data: (req) {
          final pending = req?.status == DeviceRequestStatus.pending;
          final approvedUnused = req?.status == DeviceRequestStatus.approved && req?.usedAt == null;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(l10n.deviceTransferInfo),
              const SizedBox(height: 16),
              if (req != null) ...[_StatusCard(request: req), const SizedBox(height: 16)],
              // Onaylı izin kullanılmadan yeni talep gönderilemez
              if (!approvedUnused)
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 12)],
                      TextFormField(
                        controller: _reason,
                        maxLength: 300,
                        minLines: 3,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: l10n.deviceTransferReasonLabel,
                          hintText: l10n.deviceTransferReasonHint,
                          alignLabelWithHint: true,
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? l10n.validationRequired : null,
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: _sending ? null : _send,
                        icon: const Icon(Icons.send_outlined),
                        label: Text(pending ? l10n.deviceTransferUpdate : l10n.deviceTransferSend),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _StatusCard extends ConsumerWidget {
  const _StatusCard({required this.request});

  final MyDeviceRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final r = request;
    final (icon, color, title, body) = switch (r) {
      MyDeviceRequest(usedAt: _?) => (
        Icons.check_circle,
        Colors.green,
        l10n.transferUsed,
        l10n.transferUsedBody(r.newDevice?.label ?? '-'),
      ),
      MyDeviceRequest(status: DeviceRequestStatus.approved) => (
        Icons.verified,
        Colors.green,
        l10n.transferApproved,
        l10n.transferApprovedBody,
      ),
      MyDeviceRequest(status: DeviceRequestStatus.rejected) => (
        Icons.cancel,
        scheme.error,
        l10n.transferRejected,
        l10n.transferRejectedBody,
      ),
      _ => (Icons.hourglass_top, scheme.tertiary, l10n.transferPending, l10n.transferPendingBody),
    };
    final canLogout = r.status == DeviceRequestStatus.approved && r.usedAt == null;
    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
              ],
            ),
            const SizedBox(height: 8),
            Text(body),
            const SizedBox(height: 8),
            Text('"${r.message}"', style: Theme.of(context).textTheme.bodySmall),
            if (canLogout) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () async {
                  if (await confirmLogout(context)) {
                    await ref.read(authControllerProvider.notifier).logout();
                  }
                },
                icon: const Icon(Icons.logout),
                label: Text(l10n.logoutNow),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
