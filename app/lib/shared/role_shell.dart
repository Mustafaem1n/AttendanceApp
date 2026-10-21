import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_controller.dart';
import '../features/auth/user.dart';
import '../features/teacher/device_requests_repository.dart';
import '../l10n/app_localizations.dart';

/// Öğrenci ve öğretmen için alt bar: Ana sayfa · Ders programım · Profil.
class RoleShell extends ConsumerWidget {
  const RoleShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final role = ref.watch(authControllerProvider).value?.role;
    // Öğretmene gelen bekleyen talepler Profil sekmesinde rozet olarak görünür
    final pending = role == null || role == UserRole.student
        ? 0
        : ref.watch(pendingDeviceRequestCountProvider).value ?? 0;
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        // Aynı sekmeye tekrar dokununca o sekmenin başına dön
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: l10n.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.calendar_month_outlined),
            selectedIcon: const Icon(Icons.calendar_month),
            label: l10n.navSchedule,
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pending > 0,
              label: Text('$pending'),
              child: const Icon(Icons.person_outline),
            ),
            selectedIcon: Badge(
              isLabelVisible: pending > 0,
              label: Text('$pending'),
              child: const Icon(Icons.person),
            ),
            label: l10n.navProfile,
          ),
        ],
      ),
    );
  }
}
