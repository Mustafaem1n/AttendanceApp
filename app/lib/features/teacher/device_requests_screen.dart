import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../device_request/models.dart';
import 'device_requests_repository.dart';

class DeviceRequestsScreen extends ConsumerStatefulWidget {
  const DeviceRequestsScreen({super.key});

  @override
  ConsumerState<DeviceRequestsScreen> createState() => _DeviceRequestsScreenState();
}

class _DeviceRequestsScreenState extends ConsumerState<DeviceRequestsScreen> {
  DeviceRequestStatus? _filter = DeviceRequestStatus.pending;

  /// Karar işlemi süren talepler (butonlar kilitlenir).
  final _busy = <int>{};

  void _reload() {
    ref.invalidate(adminDeviceRequestsProvider);
    ref.invalidate(pendingDeviceRequestCountProvider);
  }

  Future<void> _decide(AdminDeviceRequest request, {required bool approve}) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(approve ? l10n.approveConfirmTitle : l10n.rejectConfirmTitle),
        content: Text(switch ((approve, request.kind)) {
          (true, DeviceRequestKind.transfer) => l10n.approveTransferBody(request.student.fullName),
          (true, _) => l10n.approveConfirmBody(request.student.fullName),
          _ => request.student.fullName,
        }),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: approve
                ? null
                : FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: Text(approve ? l10n.approve : l10n.reject),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !mounted) return;

    setState(() => _busy.add(request.id));
    final repo = ref.read(adminDeviceRequestsRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await (approve ? repo.approve(request.id) : repo.reject(request.id));
      messenger.showSnackBar(
        SnackBar(content: Text(approve ? l10n.requestApproved : l10n.requestRejected)),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.apiError(e))));
    } finally {
      if (mounted) setState(() => _busy.remove(request.id));
      // Hata durumunda da (ör. başka öğretmen karar verdi) güncel liste gösterilir.
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final requests = ref.watch(adminDeviceRequestsProvider(_filter));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.deviceRequestsTitle),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), tooltip: l10n.refresh, onPressed: _reload),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<DeviceRequestStatus?>(
              segments: [
                ButtonSegment(
                  value: DeviceRequestStatus.pending,
                  label: Text(l10n.deviceRequestsPending),
                ),
                ButtonSegment(value: null, label: Text(l10n.deviceRequestsAll)),
              ],
              selected: {_filter},
              onSelectionChanged: (s) => setState(() => _filter = s.first),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                _reload();
                await ref.read(adminDeviceRequestsProvider(_filter).future);
              },
              child: switch (requests) {
                AsyncData(:final value) when value.isEmpty => ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(48),
                      child: Column(
                        children: [
                          const Icon(Icons.inbox_outlined, size: 56),
                          const SizedBox(height: 12),
                          Text(
                            _filter == null
                                ? l10n.deviceRequestsEmptyAll
                                : l10n.deviceRequestsEmpty,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                AsyncData(:final value) => ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: value.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _RequestCard(
                    request: value[i],
                    busy: _busy.contains(value[i].id),
                    onApprove: () => _decide(value[i], approve: true),
                    onReject: () => _decide(value[i], approve: false),
                  ),
                ),
                AsyncError(:final error) => ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(48),
                      child: Column(
                        children: [
                          Text(
                            error is ApiException ? l10n.apiError(error) : l10n.errorUnknown,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(onPressed: _reload, child: Text(l10n.retry)),
                        ],
                      ),
                    ),
                  ],
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final AdminDeviceRequest request;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final format = DateFormat.yMMMd(l10n.localeName).add_Hm();
    final student = request.student;

    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(child: Text(student.firstName.characters.first)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(student.fullName, style: theme.textTheme.titleMedium),
                      Text(
                        [student.studentNo, student.email].nonNulls.join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                _StatusChip(request.status),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('"${request.message}"'),
            ),
            const SizedBox(height: 12),
            Text(
              request.kind == DeviceRequestKind.transfer ? l10n.kindTransfer : l10n.kindNewDevice,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            _DeviceCompare(oldDevice: request.oldDevice, newDevice: request.newDevice),
            if (request.usedAt != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(l10n.transferUsedAt, style: theme.textTheme.bodySmall),
              ),
            const SizedBox(height: 8),
            Text(
              request.decidedAt == null
                  ? format.format(request.createdAt)
                  : l10n.decidedBy(request.decidedByName ?? '-', format.format(request.decidedAt!)),
              style: theme.textTheme.bodySmall,
            ),
            if (request.status == DeviceRequestStatus.pending && !request.canDecide)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Icon(Icons.admin_panel_settings_outlined, size: 18, color: theme.hintColor),
                    const SizedBox(width: 6),
                    Expanded(child: Text(l10n.superAdminDecides, style: theme.textTheme.bodySmall)),
                  ],
                ),
              ),
            if (request.status == DeviceRequestStatus.pending && request.canDecide) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: busy ? null : onReject,
                      style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
                      child: Text(l10n.reject),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: busy ? null : onApprove,
                      child: busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.approve),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DeviceCompare extends StatelessWidget {
  const _DeviceCompare({required this.oldDevice, required this.newDevice});

  final DeviceSummary? oldDevice;

  /// İzin talebinde öğrenci izni kullanana kadar yok.
  final DeviceSummary? newDevice;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget side(String label, String value, IconData icon) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 2),
          Row(
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 4),
              Flexible(child: Text(value)),
            ],
          ),
        ],
      ),
    );

    return Row(
      children: [
        side(l10n.oldDevice, oldDevice?.label ?? l10n.noDevice, Icons.phone_android),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Icon(Icons.arrow_forward),
        ),
        side(l10n.newDevice, newDevice?.label ?? l10n.newDeviceNotYet, Icons.smartphone),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);

  final DeviceRequestStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (status) {
      DeviceRequestStatus.pending => (l10n.statusPending, scheme.tertiary),
      DeviceRequestStatus.approved => (l10n.statusApproved, Colors.green),
      DeviceRequestStatus.rejected => (l10n.statusRejected, scheme.error),
    };
    return Chip(
      label: Text(label),
      labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
      side: BorderSide(color: color),
      visualDensity: VisualDensity.compact,
    );
  }
}
