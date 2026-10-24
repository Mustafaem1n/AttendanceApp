import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../core/validators.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/password_field.dart';
import '../auth/user.dart';

class TeachersRepository {
  TeachersRepository(this._dio);

  final Dio _dio;

  Future<List<AppUser>> list() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/super/teachers');
    return [for (final t in res.data!) AppUser.fromJson(t as Map<String, dynamic>)];
  });

  Future<AppUser> create({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/super/teachers',
      data: {'first_name': firstName, 'last_name': lastName, 'email': email, 'password': password},
    );
    return AppUser.fromJson(res.data!);
  });
}

final teachersRepositoryProvider = Provider<TeachersRepository>(
  (ref) => TeachersRepository(ref.watch(dioProvider)),
);

final teachersProvider = FutureProvider.autoDispose<List<AppUser>>(
  (ref) => ref.watch(teachersRepositoryProvider).list(),
);

class TeachersScreen extends ConsumerWidget {
  const TeachersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final teachers = ref.watch(teachersProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.teachersTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final created = await showDialog<bool>(
            context: context,
            builder: (_) => const _TeacherDialog(),
          );
          if ((created ?? false) && context.mounted) showSnack(context, l10n.teacherCreated);
        },
        icon: const Icon(Icons.person_add_alt),
        label: Text(l10n.newTeacher),
      ),
      body: AsyncView(
        value: teachers,
        onRetry: () => ref.invalidate(teachersProvider),
        data: (list) => list.isEmpty
            ? EmptyState(
                icon: Icons.co_present_outlined,
                message: l10n.noTeachers,
                hint: l10n.noTeachersHint,
              )
            : ListView.separated(
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) => ListTile(
                  leading: CircleAvatar(child: Text(list[i].firstName.characters.first)),
                  title: Text(list[i].fullName),
                  subtitle: Text(list[i].email),
                ),
              ),
      ),
    );
  }
}

class _TeacherDialog extends ConsumerStatefulWidget {
  const _TeacherDialog();

  @override
  ConsumerState<_TeacherDialog> createState() => _TeacherDialogState();
}

class _TeacherDialogState extends ConsumerState<_TeacherDialog> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(teachersRepositoryProvider)
          .create(
            firstName: _firstName.text.trim(),
            lastName: _lastName.text.trim(),
            email: _email.text.trim(),
            password: _password.text,
          );
      ref.invalidate(teachersProvider);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = AppLocalizations.of(context).apiError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.newTeacher),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null)
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              TextFormField(
                controller: _firstName,
                decoration: InputDecoration(labelText: l10n.firstNameLabel),
                validator: Validators.required(l10n),
              ),
              TextFormField(
                controller: _lastName,
                decoration: InputDecoration(labelText: l10n.lastNameLabel),
                validator: Validators.required(l10n),
              ),
              TextFormField(
                controller: _email,
                decoration: InputDecoration(labelText: l10n.teacherEmailLabel),
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email(l10n),
              ),
              const SizedBox(height: 8),
              PasswordField(
                controller: _password,
                label: l10n.initialPasswordLabel,
                autofillHints: const [AutofillHints.newPassword],
                validator: Validators.password(l10n),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
        FilledButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
      ],
    );
  }
}
