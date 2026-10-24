import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/layout.dart';
import '../auth/user.dart';
import 'accounts_repository.dart';
import '../teacher/student_detail_screen.dart';
import 'reset_password.dart';

typedef UserQuery = ({String text, UserRole? role, int page});

const usersPageSize = 50;

/// Bir sayfa kullanıcı; bir fazlası istenir ki sonraki sayfa olup olmadığı anlaşılsın.
final usersSearchProvider = FutureProvider.autoDispose.family<List<AppUser>, UserQuery>(
  (ref, q) => ref
      .watch(accountsRepositoryProvider)
      .search(q.text, role: q.role, offset: q.page * usersPageSize, limit: usersPageSize + 1),
);

/// Super admin: kullanıcı arama, şifre sıfırlama, hesabı devre dışı bırakma, öğrenci silme.
/// Geniş ekranda tablo + çoklu seçimle toplu devre dışı bırakma / etkinleştirme.
class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  UserQuery _query = (text: '', role: null, page: 0);
  final _selected = <int>{};
  bool _bulkRunning = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _setQuery(UserQuery q) => setState(() {
    _query = q;
    _selected.clear();
  });

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _setQuery((text: value.trim(), role: _query.role, page: 0));
    });
  }

  Future<void> _bulkSetActive(bool active) async {
    final l10n = AppLocalizations.of(context);
    final ids = _selected.toList();
    if (!active) {
      final ok = await confirmDialog(
        context,
        title: l10n.bulkDisableConfirm(ids.length),
        confirmLabel: l10n.disableAccount,
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _bulkRunning = true);
    final repo = ref.read(accountsRepositoryProvider);
    var done = 0;
    ApiException? lastError;
    for (final id in ids) {
      try {
        await repo.setActive(id, active: active);
        done++;
      } on ApiException catch (e) {
        lastError = e; // ör. kendi hesabı: diğerleri yine güncellenir
      }
    }
    if (!mounted) return;
    setState(() {
      _bulkRunning = false;
      _selected.clear();
    });
    ref.invalidate(usersSearchProvider(_query));
    showSnack(
      context,
      [l10n.bulkDone(done), if (lastError != null) l10n.apiError(lastError)].join(' · '),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final users = ref.watch(usersSearchProvider(_query));
    final wide = isWideLayout(context);
    final roles = <(UserRole?, String)>[
      (null, l10n.filterAll),
      (UserRole.student, l10n.roleStudent),
      (UserRole.admin, l10n.roleTeacher),
      (UserRole.superAdmin, l10n.roleSuperAdmin),
    ];

    final searchField = TextField(
      controller: _search,
      onChanged: _onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: l10n.usersSearchHint,
        border: const OutlineInputBorder(),
        isDense: wide,
      ),
    );
    final roleChips = Wrap(
      spacing: 8,
      children: [
        for (final (role, label) in roles)
          ChoiceChip(
            label: Text(label),
            selected: _query.role == role,
            onSelected: (_) => _setQuery((text: _query.text, role: role, page: 0)),
          ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.usersTitle)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Row(
                children: [
                  SizedBox(width: 360, child: searchField),
                  const SizedBox(width: 16),
                  Expanded(child: roleChips),
                ],
              ),
            )
          else ...[
            Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: searchField),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: roleChips,
            ),
          ],
          if (wide && _selected.isNotEmpty)
            _BulkBar(
              count: _selected.length,
              running: _bulkRunning,
              onDisable: () => _bulkSetActive(false),
              onEnable: () => _bulkSetActive(true),
              onClear: () => setState(_selected.clear),
            ),
          const Divider(height: 1),
          Expanded(
            child: AsyncView(
              value: users,
              onRetry: () => ref.invalidate(usersSearchProvider(_query)),
              data: (list) {
                final page = list.take(usersPageSize).toList();
                final hasNext = list.length > usersPageSize;
                if (page.isEmpty) {
                  return EmptyState(
                    icon: Icons.person_search_outlined,
                    message: l10n.usersNoResults,
                  );
                }
                final pager = _Pager(
                  page: _query.page,
                  hasNext: hasNext,
                  onPage: (p) => _setQuery((text: _query.text, role: _query.role, page: p)),
                );
                if (wide) {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                    children: [
                      _UsersTable(
                        users: page,
                        query: _query,
                        selected: _selected,
                        onSelect: (id, value) =>
                            setState(() => value ? _selected.add(id) : _selected.remove(id)),
                        onSelectAll: (value) => setState(() {
                          _selected.clear();
                          if (value) _selected.addAll(page.map((u) => u.id));
                        }),
                      ),
                      if (_query.page > 0 || hasNext) pager,
                    ],
                  );
                }
                return ListView.separated(
                  itemCount: page.length + (_query.page > 0 || hasNext ? 1 : 0),
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) =>
                      i == page.length ? pager : _UserTile(user: page[i], query: _query),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BulkBar extends StatelessWidget {
  const _BulkBar({
    required this.count,
    required this.running,
    required this.onDisable,
    required this.onEnable,
    required this.onClear,
  });

  final int count;
  final bool running;
  final VoidCallback onDisable;
  final VoidCallback onEnable;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Row(
          children: [
            IconButton(
              tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
              onPressed: running ? null : onClear,
              icon: const Icon(Icons.close),
            ),
            Text(l10n.selectedCount(count)),
            const Spacer(),
            if (running)
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: running ? null : onEnable,
              icon: const Icon(Icons.check_circle_outline),
              label: Text(l10n.enableAccount),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: running ? null : onDisable,
              style: FilledButton.styleFrom(backgroundColor: scheme.error),
              icon: const Icon(Icons.block),
              label: Text(l10n.disableAccount),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pager extends StatelessWidget {
  const _Pager({required this.page, required this.hasNext, required this.onPage});

  final int page;
  final bool hasNext;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: l10n.previousPage,
            onPressed: page > 0 ? () => onPage(page - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Text(l10n.pageLabel(page + 1)),
          IconButton(
            tooltip: l10n.nextPage,
            onPressed: hasNext ? () => onPage(page + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

class _DisabledBadge extends StatelessWidget {
  const _DisabledBadge();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        AppLocalizations.of(context).accountDisabledBadge,
        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onErrorContainer),
      ),
    );
  }
}

class _UsersTable extends StatelessWidget {
  const _UsersTable({
    required this.users,
    required this.query,
    required this.selected,
    required this.onSelect,
    required this.onSelectAll,
  });

  final List<AppUser> users;
  final UserQuery query;
  final Set<int> selected;
  final void Function(int id, bool value) onSelect;
  final ValueChanged<bool> onSelectAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: _ScrollableTable(
        child: DataTable(
          headingRowColor: WidgetStatePropertyAll(theme.colorScheme.surfaceContainerHigh),
          onSelectAll: (v) => onSelectAll(v ?? false),
          columns: [
            DataColumn(label: Text(l10n.colStudent)),
            DataColumn(label: Text(l10n.colRole)),
            DataColumn(label: Text(l10n.colStudentNo)),
            DataColumn(label: Text(l10n.colEmail)),
            DataColumn(label: Text(l10n.colStatus)),
            const DataColumn(label: SizedBox.shrink()),
          ],
          rows: [
            for (final u in users)
              DataRow(
                selected: selected.contains(u.id),
                onSelectChanged: (v) => onSelect(u.id, v ?? false),
                cells: [
                  DataCell(
                    Text(
                      u.fullName,
                      style: TextStyle(
                        color: !u.isActive
                            ? theme.colorScheme.outline
                            : u.role == UserRole.student
                            ? theme.colorScheme.primary
                            : null,
                      ),
                    ),
                    onTap: u.role == UserRole.student ? () => openStudent(context, u.id) : null,
                  ),
                  DataCell(Text(l10n.roleName(u.role))),
                  DataCell(Text(u.studentNo ?? '')),
                  DataCell(Text(u.email)),
                  DataCell(u.isActive ? const SizedBox.shrink() : const _DisabledBadge()),
                  DataCell(_UserMenu(user: u, query: query)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.query});

  final AppUser user;
  final UserQuery query;

  @override
  Widget build(BuildContext context) {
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
          if (disabled) ...[const SizedBox(width: 8), const _DisabledBadge()],
        ],
      ),
      subtitle: Text([l10n.roleName(user.role), user.studentNo, user.email].nonNulls.join(' · ')),
      trailing: _UserMenu(user: user, query: query),
      onTap: user.role == UserRole.student ? () => openStudent(context, user.id) : null,
    );
  }
}

/// Kullanıcı işlemleri: şifre sıfırla, devre dışı bırak / etkinleştir, (öğrenci) sil.
class _UserMenu extends ConsumerWidget {
  const _UserMenu({required this.user, required this.query});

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
    return PopupMenuButton<String>(
      onSelected: (action) => switch (action) {
        'reset' => resetPasswordFlow(context, ref, userId: user.id, name: user.fullName),
        'delete' => _delete(context, ref),
        _ => _setActive(context, ref, disabled),
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'reset',
          child: ListTile(leading: const Icon(Icons.key_outlined), title: Text(l10n.resetPassword)),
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
    );
  }
}

/// Tablo geniş ekranı doldurur; sığmazsa yatay kaydırılır (sütunlar sıkışmaz).
class _ScrollableTable extends StatelessWidget {
  const _ScrollableTable({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: constraints.maxWidth),
        child: child,
      ),
    ),
  );
}
