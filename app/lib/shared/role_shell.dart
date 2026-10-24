import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/error_messages.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/user.dart';
import '../features/courses/terms_repository.dart';
import '../features/teacher/device_requests_repository.dart';
import '../l10n/app_localizations.dart';
import 'layout.dart';

/// Rol kabuğu. Telefon: alt bar (Ana sayfa · Ders programım · Profil).
/// Geniş ekranda öğretmen ve super admin: sol menü (web paneli).
class RoleShell extends ConsumerWidget {
  const RoleShell({super.key, required this.shell, required this.location});

  final StatefulNavigationShell shell;

  /// Şu anki yol: sol menüde seçili öğeyi belirler (aynı dal içinde birden fazla öğe var).
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final role = user?.role;
    final staff = role != null && role != UserRole.student;
    // Öğretmene gelen bekleyen talepler rozet olarak görünür
    final pending = staff ? ref.watch(pendingDeviceRequestCountProvider).value ?? 0 : 0;

    if (staff && isWideLayout(context)) {
      return Scaffold(
        body: Row(
          children: [
            StaffSideNav(role: role, location: location, pending: pending),
            const VerticalDivider(width: 1),
            Expanded(child: shell),
          ],
        ),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: _BottomBar(shell: shell, role: role, pending: pending),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.shell, required this.role, required this.pending});

  final StatefulNavigationShell shell;
  final UserRole? role;
  final int pending;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget badged(IconData icon) =>
        Badge(isLabelVisible: pending > 0, label: Text('$pending'), child: Icon(icon));
    return NavigationBar(
      selectedIndex: shell.currentIndex,
      onDestinationSelected: (i) {
        // Ana sayfaya tekrar dokununca rolün ana sayfasına dön (super admin: /super)
        if (i == 0 && i == shell.currentIndex && role != null) {
          context.go(role!.homePath);
          return;
        }
        // Aynı sekmeye tekrar dokununca o sekmenin başına dön
        shell.goBranch(i, initialLocation: i == shell.currentIndex);
      },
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
          icon: badged(Icons.person_outline),
          selectedIcon: badged(Icons.person),
          label: l10n.navProfile,
        ),
      ],
    );
  }
}

/// Sol menü öğesi: hedef yol ve hangi yollarda seçili sayıldığı.
class _NavItem {
  const _NavItem(this.icon, this.selectedIcon, this.label, this.path, this.matches);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String path;
  final bool Function(String location) matches;
}

class StaffSideNav extends ConsumerWidget {
  const StaffSideNav({
    super.key,
    required this.role,
    required this.location,
    required this.pending,
  });

  final UserRole role;
  final String location;
  final int pending;

  List<_NavItem> _items(AppLocalizations l10n) {
    final superAdmin = role == UserRole.superAdmin;
    bool under(String prefix, String l) => l == prefix || l.startsWith('$prefix/');
    final requests = ['/teacher/requests', '/teacher/profile/requests', '/super/device-requests'];
    return [
      _NavItem(
        Icons.space_dashboard_outlined,
        Icons.space_dashboard,
        l10n.navOverview,
        role.homePath,
        (l) => l == '/teacher' || l == '/super',
      ),
      _NavItem(
        Icons.menu_book_outlined,
        Icons.menu_book,
        l10n.myCourses,
        '/teacher/courses',
        (l) => under('/teacher/courses', l),
      ),
      _NavItem(
        Icons.calendar_month_outlined,
        Icons.calendar_month,
        l10n.navSchedule,
        '/teacher/schedule',
        (l) => under('/teacher/schedule', l),
      ),
      _NavItem(
        Icons.phonelink_setup_outlined,
        Icons.phonelink_setup,
        l10n.requestsTitle,
        '/teacher/requests',
        (l) => requests.any((p) => under(p, l)),
      ),
      if (superAdmin) ...[
        _NavItem(
          Icons.library_books_outlined,
          Icons.library_books,
          l10n.allCoursesTitle,
          '/super/courses',
          (l) => under('/super/courses', l),
        ),
        _NavItem(
          Icons.manage_accounts_outlined,
          Icons.manage_accounts,
          l10n.usersTitle,
          '/super/users',
          (l) => under('/super/users', l),
        ),
        _NavItem(
          Icons.co_present_outlined,
          Icons.co_present,
          l10n.teachersTitle,
          '/super/teachers',
          (l) => under('/super/teachers', l),
        ),
        _NavItem(
          Icons.date_range_outlined,
          Icons.date_range,
          l10n.termsTitle,
          '/super/terms',
          (l) => under('/super/terms', l),
        ),
      ],
      _NavItem(
        Icons.person_outline,
        Icons.person,
        l10n.navProfile,
        '/teacher/profile',
        (l) => under('/teacher/profile', l) && !requests.any((p) => under(p, l)),
      ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final items = _items(l10n);
    final selected = items.indexWhere((i) => i.matches(location));
    final extended = MediaQuery.sizeOf(context).width >= kExtendedNavBreakpoint;
    final user = ref.watch(authControllerProvider).value;
    final term = ref.watch(activeTermProvider).value;
    final requestsIndex = items.indexWhere((i) => i.path == '/teacher/requests');

    return NavigationRail(
      extended: extended,
      minExtendedWidth: 232,
      labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
      selectedIndex: selected < 0 ? null : selected,
      onDestinationSelected: (i) => context.go(items[i].path),
      leading: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: extended
            ? SizedBox(
                width: 200,
                child: Row(
                  children: [
                    Image.asset('assets/icons/app_icon.png', width: 32, height: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.appTitle,
                        style: theme.textTheme.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              )
            : Image.asset('assets/icons/app_icon.png', width: 32, height: 32),
      ),
      trailing: Expanded(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: extended && user != null
                ? SizedBox(
                    width: 200,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.fullName, style: theme.textTheme.titleSmall),
                        Text(l10n.roleName(user.role), style: theme.textTheme.bodySmall),
                        if (term != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              term.name,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  )
                : Tooltip(
                    message: [user?.fullName, term?.name].nonNulls.join('\n'),
                    child: CircleAvatar(
                      radius: 16,
                      child: Text(user?.firstName.characters.first ?? '?'),
                    ),
                  ),
          ),
        ),
      ),
      destinations: [
        for (final (i, item) in items.indexed)
          NavigationRailDestination(
            icon: i == requestsIndex
                ? Badge(
                    isLabelVisible: pending > 0,
                    label: Text('$pending'),
                    child: Icon(item.icon),
                  )
                : Icon(item.icon),
            selectedIcon: Icon(item.selectedIcon),
            label: Text(item.label),
          ),
      ],
    );
  }
}
