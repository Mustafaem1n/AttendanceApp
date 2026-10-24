import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../core/error_messages.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/layout.dart';
import '../../shared/schedule/format.dart';
import '../auth/user.dart';
import '../courses/models.dart';
import 'teachers_screen.dart';

/// Super admin listesindeki ders: dersin öğretmeniyle.
class AdminCourse {
  const AdminCourse({
    required this.course,
    required this.teacherId,
    required this.teacherName,
    required this.teacherEmail,
  });

  final Course course;
  final int teacherId;
  final String teacherName;
  final String teacherEmail;

  int get studentCount => course.sections.fold(0, (sum, s) => sum + s.studentCount);

  factory AdminCourse.fromJson(Map<String, dynamic> json) {
    final t = json['teacher'] as Map<String, dynamic>;
    return AdminCourse(
      course: Course.fromJson(json),
      teacherId: t['id'] as int,
      teacherName: '${t['first_name']} ${t['last_name']}',
      teacherEmail: t['email'] as String,
    );
  }
}

class AdminCoursesRepository {
  AdminCoursesRepository(this._dio);

  final Dio _dio;

  Future<List<AdminCourse>> list({String query = '', int? teacherId}) => guardApi(() async {
    final res = await _dio.get<List<dynamic>>(
      '/super/courses',
      queryParameters: {if (query.isNotEmpty) 'q': query, 'teacher_id': ?teacherId},
    );
    return [for (final c in res.data!) AdminCourse.fromJson(c as Map<String, dynamic>)];
  });

  Future<AdminCourse> transfer(int courseId, int teacherId) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/super/courses/$courseId/transfer',
      data: {'teacher_id': teacherId},
    );
    return AdminCourse.fromJson(res.data!);
  });
}

final adminCoursesRepositoryProvider = Provider<AdminCoursesRepository>(
  (ref) => AdminCoursesRepository(ref.watch(dioProvider)),
);

typedef AdminCourseQuery = ({String text, int? teacherId});

final adminCoursesProvider = FutureProvider.autoDispose.family<List<AdminCourse>, AdminCourseQuery>(
  (ref, q) => ref.watch(adminCoursesRepositoryProvider).list(query: q.text, teacherId: q.teacherId),
);

/// Super admin: aktif dönemdeki tüm dersler, öğretmenleriyle; dersi başka öğretmene devretme
/// (ör. öğretmen ayrıldı veya dönem ortasında değişti).
class AllCoursesScreen extends ConsumerStatefulWidget {
  const AllCoursesScreen({super.key});

  @override
  ConsumerState<AllCoursesScreen> createState() => _AllCoursesScreenState();
}

class _AllCoursesScreenState extends ConsumerState<AllCoursesScreen> {
  Timer? _debounce;
  AdminCourseQuery _query = (text: '', teacherId: null);

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _query = (text: value.trim(), teacherId: _query.teacherId));
    });
  }

  Future<void> _transfer(AdminCourse c) async {
    final l10n = AppLocalizations.of(context);
    final result = await showDialog<AdminCourse>(
      context: context,
      builder: (_) => _TransferDialog(course: c),
    );
    if (result == null || !mounted) return;
    ref.invalidate(adminCoursesProvider);
    showSnack(context, l10n.courseTransferred(result.course.code, result.teacherName));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final courses = ref.watch(adminCoursesProvider(_query));
    final teachers = ref.watch(teachersProvider).value ?? const <AppUser>[];
    final wide = isWideLayout(context);

    final filters = Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: wide ? 320 : double.infinity,
          child: TextField(
            onChanged: _onSearch,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: l10n.searchCoursesHint,
              isDense: true,
            ),
          ),
        ),
        DropdownButton<int?>(
          value: _query.teacherId,
          underline: const SizedBox.shrink(),
          hint: Text(l10n.allTeachers),
          items: [
            DropdownMenuItem(value: null, child: Text(l10n.allTeachers)),
            for (final t in teachers) DropdownMenuItem(value: t.id, child: Text(t.fullName)),
          ],
          onChanged: (id) => setState(() => _query = (text: _query.text, teacherId: id)),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.allCoursesTitle)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 12, wide ? 24 : 16, 12),
            child: filters,
          ),
          const Divider(height: 1),
          Expanded(
            child: AsyncView(
              value: courses,
              onRetry: () => ref.invalidate(adminCoursesProvider(_query)),
              data: (list) {
                if (list.isEmpty) {
                  return EmptyState(icon: Icons.menu_book_outlined, message: l10n.noCoursesInTerm);
                }
                if (!wide) {
                  return ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final c = list[i];
                      return ListTile(
                        title: Text('${c.course.code} · ${c.course.name}'),
                        subtitle: Text('${c.teacherName} · ${l10n.studentCount(c.studentCount)}'),
                        trailing: TextButton(
                          onPressed: () => _transfer(c),
                          child: Text(l10n.transferCourse),
                        ),
                      );
                    },
                  );
                }
                return ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: LayoutBuilder(
                        builder: (context, constraints) => SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: constraints.maxWidth),
                            child: DataTable(
                              columns: [
                                DataColumn(label: Text(l10n.colCourse)),
                                DataColumn(label: Text(l10n.colTeacher)),
                                DataColumn(label: Text(l10n.colSections)),
                                DataColumn(label: Text(l10n.students), numeric: true),
                                const DataColumn(label: SizedBox.shrink()),
                              ],
                              rows: [
                                for (final c in list)
                                  DataRow(
                                    cells: [
                                      DataCell(
                                        Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(c.course.code, style: theme.textTheme.titleSmall),
                                            Text(c.course.name, style: theme.textTheme.bodySmall),
                                          ],
                                        ),
                                      ),
                                      DataCell(
                                        Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(c.teacherName),
                                            Text(c.teacherEmail, style: theme.textTheme.bodySmall),
                                          ],
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          c.course.sections
                                              .map((s) => sectionLabel(l10n, s.name))
                                              .join(', '),
                                        ),
                                      ),
                                      DataCell(Text('${c.studentCount}')),
                                      DataCell(
                                        OutlinedButton.icon(
                                          onPressed: () => _transfer(c),
                                          icon: const Icon(Icons.swap_horiz, size: 18),
                                          label: Text(l10n.transferCourse),
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TransferDialog extends ConsumerStatefulWidget {
  const _TransferDialog({required this.course});

  final AdminCourse course;

  @override
  ConsumerState<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends ConsumerState<_TransferDialog> {
  int? _teacherId;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final id = _teacherId;
    if (id == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(adminCoursesRepositoryProvider)
          .transfer(widget.course.course.id, id);
      if (mounted) Navigator.pop(context, result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = AppLocalizations.of(context).apiError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final teachers = ref.watch(teachersProvider);
    final c = widget.course;
    return AlertDialog(
      title: Text(l10n.transferCourseTitle(c.course.code)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.transferCourseBody),
            const SizedBox(height: 16),
            Text('${l10n.colTeacher}: ${c.teacherName}', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            AsyncView(
              value: teachers,
              onRetry: () => ref.invalidate(teachersProvider),
              skeleton: const Skeleton(child: SkeletonBox(height: 48, radius: 12)),
              data: (list) => DropdownButtonFormField<int>(
                initialValue: _teacherId,
                decoration: InputDecoration(labelText: l10n.selectTeacher),
                items: [
                  for (final t in list)
                    if (t.id != c.teacherId && t.isActive)
                      DropdownMenuItem(value: t.id, child: Text(t.fullName)),
                ],
                onChanged: (id) => setState(() => _teacherId = id),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: _saving || _teacherId == null ? null : _save,
          child: Text(l10n.transferCourse),
        ),
      ],
    );
  }
}
