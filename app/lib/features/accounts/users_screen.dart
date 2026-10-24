import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../auth/user.dart';
import 'accounts_repository.dart';
import 'reset_password.dart';

typedef UserQuery = ({String text, UserRole? role});

final usersSearchProvider = FutureProvider.autoDispose.family<List<AppUser>, UserQuery>(
  (ref, q) => ref.watch(accountsRepositoryProvider).search(q.text, role: q.role),
);

/// Super admin: kullanıcı arama, şifre sıfırlama, hesabı devre dışı bırakma.
class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  UserQuery _query = (text: '', role: null);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _query = (text: value.trim(), role: _query.role));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final users = ref.watch(usersSearchProvider(_query));
    final roles = <(UserRole?, String)>[
      (null, l10n.filterAll),
      (UserRole.student, l10n.roleStudent),
      (UserRole.admin, l10n.roleTeacher),
      (UserRole.superAdmin, l10n.roleSuperAdmin),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.usersTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _search,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: l10n.usersSearchHint,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (role, label) in roles)
                  ChoiceChip(
                    label: Text(label),
                    selected: _query.role == role,
                    onSelected: (_) => setState(() => _query = (text: _query.text, role: role)),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: AsyncView(
              value: users,
              onRetry: () => ref.invalidate(usersSearchProvider(_query)),
              data: (list) => list.isEmpty
                  ? EmptyState(icon: Icons.person_search_outlined, message: l10n.usersNoResults)
                  : ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) => _UserTile(user: list[i], query: _query),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UserTile extends ConsumerWidget {
  const _UserTile({required this.user, required this.query});

  final AppUser user;
  final UserQuery query;

  Future<void> _setActive(BuildContext context, WidgetRef ref, bool active) async {
    final l10n = AppLocalizations.of(context);
    if (!active) {
      final ok = await confirmDialog(
        context,
        title: l10n.disableAccount,
        body: l10n.disableAccountConfirm(user.fullName),
        confirmLabel: l10n.disableAccount,
        destructive: true,
      );
      if (!ok || !context.mounted) return;
    }
    try {
      await ref.read(accountsRepositoryProvider).setActive(user.id, active: active);
      ref.invalidate(usersSearchProvider(query));
      if (context.mounted) {
        showSnack(context, active ? l10n.accountEnabledDone : l10n.accountDisabledDone);
      }
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, l10n.apiError(e));
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmDialog(
      context,
      title: l10n.deleteStudentConfirm(user.fullName),
      body: l10n.deleteStudentBody,
      confirmLabel: l10n.deleteStudent,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(accountsRepositoryProvider).deleteStudent(user.id);
      ref.invalidate(usersSearchProvider(query));
      if (context.mounted) showSnack(context, l10n.studentDeleted);
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, l10n.apiError(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final disabled = !user.isActive;
    return ListTile(
      leading: CircleAvatar(child: Text(user.firstName.characters.first)),
      title: Row(
        children: [
          Flexible(
            child: Text(
              user.fullName,
              overflow: TextOverflow.ellipsis,
              style: disabled ? TextStyle(color: theme.colorScheme.outline) : null,
            ),
          ),
          if (disabled) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                l10n.accountDisabledBadge,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ],
      ),
      subtitle: Text([l10n.roleName(user.role), user.studentNo, user.email].nonNulls.join(' · ')),
      trailing: PopupMenuButton<String>(
        onSelected: (action) => switch (action) {
          'reset' => resetPasswordFlow(context, ref, userId: user.id, name: user.fullName),
          'delete' => _delete(context, ref),
          _ => _setActive(context, ref, disabled),
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'reset',
            child: ListTile(
              leading: const Icon(Icons.key_outlined),
              title: Text(l10n.resetPassword),
            ),
          ),
          PopupMenuItem(
            value: 'active',
            child: ListTile(
              leading: Icon(disabled ? Icons.check_circle_outline : Icons.block),
              title: Text(disabled ? l10n.enableAccount : l10n.disableAccount),
            ),
          ),
          // Yalnızca öğrenciler silinir; öğretmenler devre dışı bırakılır.
          if (user.role == UserRole.student)
            PopupMenuItem(
              value: 'delete',
              child: ListTile(
                leading: Icon(Icons.delete_forever_outlined, color: theme.colorScheme.error),
                title: Text(l10n.deleteStudent, style: TextStyle(color: theme.colorScheme.error)),
              ),
            ),
        ],
      ),
    );
  }
}
