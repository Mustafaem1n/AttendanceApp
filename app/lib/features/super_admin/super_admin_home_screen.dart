import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/home_scaffold.dart';
import '../../shared/layout.dart';
import '../dashboard/dashboard_screen.dart';
import '../teacher/device_requests_tile.dart';

class SuperAdminHomeScreen extends StatelessWidget {
  const SuperAdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Web paneli (geniş ekran): sistem özeti + öğretmen gösterge paneli
    if (isWideLayout(context)) return const StaffDashboard(superAdmin: true);
    final l10n = AppLocalizations.of(context);
    return HomeScaffold(
      showSettings: false,
      actions: [
        QuickAction(
          icon: Icons.date_range_outlined,
          label: l10n.termsTitle,
          onTap: () => context.push('/super/terms'),
        ),
        QuickAction(
          icon: Icons.co_present_outlined,
          label: l10n.teachersTitle,
          onTap: () => context.push('/super/teachers'),
        ),
        QuickAction(
          icon: Icons.library_books_outlined,
          label: l10n.allCoursesTitle,
          onTap: () => context.push('/super/courses'),
        ),
        QuickAction(
          icon: Icons.manage_accounts_outlined,
          label: l10n.usersTitle,
          onTap: () => context.push('/super/users'),
        ),
        const DeviceRequestsTile(),
        // Super admin de ders verebilir
        QuickAction(
          icon: Icons.menu_book_outlined,
          label: l10n.myCourses,
          onTap: () => context.push('/teacher/courses'),
        ),
      ],
    );
  }
}
