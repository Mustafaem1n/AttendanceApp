import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import 'device_requests_repository.dart';

/// Ana sayfadaki "Cihaz talepleri" kısayolu + bekleyen sayısı rozeti.
class DeviceRequestsTile extends ConsumerWidget {
  const DeviceRequestsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final count = ref.watch(pendingDeviceRequestCountProvider).value ?? 0;
    return Card.outlined(
      child: ListTile(
        leading: Badge(
          isLabelVisible: count > 0,
          label: Text('$count'),
          child: const Icon(Icons.phonelink_setup_outlined),
        ),
        title: Text(l10n.deviceRequestsTitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await context.push('/teacher/device-requests');
          ref.invalidate(pendingDeviceRequestCountProvider);
        },
      ),
    );
  }
}
