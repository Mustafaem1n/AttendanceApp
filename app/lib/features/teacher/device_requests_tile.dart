import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/home_scaffold.dart';
import 'device_requests_repository.dart';

/// "Cihaz talepleri" kısayolu + bekleyen sayısı rozeti.
class DeviceRequestsTile extends ConsumerWidget {
  const DeviceRequestsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return QuickAction(
      icon: Icons.phonelink_setup_outlined,
      label: AppLocalizations.of(context).deviceRequestsTitle,
      badge: ref.watch(pendingDeviceRequestCountProvider).value ?? 0,
      onTap: () async {
        await context.push('/teacher/device-requests');
        ref.invalidate(pendingDeviceRequestCountProvider);
      },
    );
  }
}
