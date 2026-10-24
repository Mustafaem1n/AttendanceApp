import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/api_error.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/async_view.dart';
import '../../shared/attendance_bar.dart';
import '../../shared/layout.dart';
import '../../shared/schedule/format.dart';
import '../absence/models.dart';
import '../accounts/reset_password.dart';
import '../device_request/models.dart';

class StudentDevice {
  const StudentDevice({
    required this.device,
    required this.isActive,
    required this.boundAt,
    this.revokedAt,
  });

  final DeviceSummary device;
  final bool isActive;
  final DateTime boundAt;
  final DateTime? revokedAt;

  factory StudentDevice.fromJson(Map<String, dynamic> json) => StudentDevice(
    device: DeviceSummary.fromJson(json),
    isActive: json['is_active'] as bool,
    boundAt: DateTime.parse(json['bound_at'] as String).toLocal(),
    revokedAt: json['revoked_at'] == null
        ? null
        : DateTime.parse(json['revoked_at'] as String).toLocal(),
  );
}

class StudentDetail {
  const StudentDetail({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.isActive,
    required this.courses,
    required this.devices,
    this.studentNo,
  });

  final int id;
  final String firstName;
  final String lastName;
  final String email;
  final String? studentNo;
  final bool isActive;
  final List<MyCourseAttendanceDetail> courses;
  final List<StudentDevice> devices;

  String get fullName => '$firstName $lastName';

  factory StudentDetail.fromJson(Map<String, dynamic> json) {
    final s = json['student'] as Map<String, dynamic>;
    return StudentDetail(
      id: s['id'] as int,
      firstName: s['first_name'] as String,
      lastName: s['last_name'] as String,
      email: s['email'] as String,
      studentNo: s['student_no'] as String?,
      isActive: json['is_active'] as bool,
      courses: [
        for (final c in json['courses'] as List<dynamic>)
          MyCourseAttendanceDetail.fromJson(c as Map<String, dynamic>),
      ],
      devices: [
        for (final d in json['devices'] as List<dynamic>)
          StudentDevice.fromJson(d as Map<String, dynamic>),
      ],
    );
  }
}

class StudentDetailRepository {
  StudentDetailRepository(this._dio);

  final Dio _dio;

  Future<StudentDetail> get(int studentId) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/admin/students/$studentId');
    return StudentDetail.fromJson(res.data!);
  });
}

final studentDetailRepositoryProvider = Provider<StudentDetailRepository>(
  (ref) => StudentDetailRepository(ref.watch(dioProvider)),
);

final studentDetailProvider = FutureProvider.autoDispose.family<StudentDetail, int>(
  (ref, id) => ref.watch(studentDetailRepositoryProvider).get(id),
);

/// Öğrenci detayı: bu dönemki derslerindeki devam durumu ve oturum geçmişi, cihazları.
/// Öğretmen yalnızca kendi derslerini, super admin tümünü görür.
class StudentDetailScreen extends ConsumerWidget {
  const StudentDetailScreen({super.key, required this.studentId});

  final int studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(studentDetailProvider(studentId));
    return Scaffold(
      appBar: AppBar(title: Text(detail.value?.fullName ?? '')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(studentDetailProvider(studentId).future),
        child: AsyncView(
          value: detail,
          onRetry: () => ref.invalidate(studentDetailProvider(studentId)),
          data: (d) {
            final wide = isWideLayout(context);
            final courses = d.courses.isEmpty
                ? [
                    Card(
                      margin: EdgeInsets.zero,
                      child: EmptyState(
                        icon: Icons.menu_book_outlined,
                        message: l10n.studentNoCourses,
                      ),
                    ),
                  ]
                : [for (final c in d.courses) _CourseCard(detail: c)];
            final devices = _DevicesCard(devices: d.devices);
            return ListView(
              padding: EdgeInsets.all(wide ? 24 : 16),
              children: [
                ContentWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(detail: d),
                      const SizedBox(height: 16),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: _Column(title: l10n.studentCoursesTitle, children: courses),
                            ),
                            const SizedBox(width: 16),
                            Expanded(flex: 2, child: devices),
                          ],
                        )
                      else ...[
                        _Column(title: l10n.studentCoursesTitle, children: courses),
                        const SizedBox(height: 16),
                        devices,
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(height: 12), c],
    ],
  );
}

class _Header extends ConsumerWidget {
  const _Header({required this.detail});

  final StudentDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text(
                    detail.firstName.characters.first,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(detail.fullName, style: theme.textTheme.titleLarge),
                        if (!detail.isActive) ...[
                          const SizedBox(width: 8),
                          Chip(
                            label: Text(l10n.accountDisabledBadge),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      [detail.studentNo, detail.email].nonNulls.join(' · '),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            OutlinedButton.icon(
              onPressed: () =>
                  resetPasswordFlow(context, ref, userId: detail.id, name: detail.fullName),
              icon: const Icon(Icons.key_outlined),
              label: Text(l10n.resetPassword),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.detail});

  final MyCourseAttendanceDetail detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = detail.course;
    final date = DateFormat.MMMd(l10n.localeName);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/teacher/courses/${c.courseId}/sections/${c.sectionId}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${c.courseCode} · ${c.courseName}',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(sectionLabel(l10n, c.sectionName), style: theme.textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: 10),
              AttendanceBar(summary: c.summary),
              if (detail.sessions.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    // Eskiden yeniye
                    for (final s in detail.sessions.reversed)
                      Tooltip(
                        message: [
                          s.present ? l10n.statPresent : l10n.statAbsent,
                          if (s.manual) l10n.manualBadge,
                        ].join(' · '),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: s.present
                                ? const Color(0xFFDCFCE7)
                                : theme.colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(8),
                            border: s.manual ? Border.all(color: theme.colorScheme.outline) : null,
                          ),
                          child: Text(
                            date.format(s.startedAt.toLocal()),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: s.present
                                  ? const Color(0xFF166534)
                                  : theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DevicesCard extends StatelessWidget {
  const _DevicesCard({required this.devices});

  final List<StudentDevice> devices;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final format = DateFormat.yMMMd(l10n.localeName);
    return PanelCard(
      title: l10n.devicesTitle,
      icon: Icons.smartphone_outlined,
      padding: const EdgeInsets.only(bottom: 8),
      child: devices.isEmpty
          ? Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: Text(l10n.noDevice))
          : Column(
              children: [
                for (final d in devices)
                  ListTile(
                    leading: Icon(
                      d.isActive ? Icons.phone_android : Icons.phonelink_erase_outlined,
                      color: d.isActive ? theme.colorScheme.primary : theme.colorScheme.outline,
                    ),
                    title: Text(d.device.label),
                    subtitle: Text(
                      [
                        l10n.deviceBoundAt(format.format(d.boundAt)),
                        if (d.revokedAt != null) l10n.deviceRevokedAt(format.format(d.revokedAt!)),
                      ].join(' · '),
                    ),
                    trailing: d.isActive ? Chip(label: Text(l10n.activeBadge)) : null,
                  ),
              ],
            ),
    );
  }
}

/// Öğrenci detayına git (web panelinde birçok listeden).
void openStudent(BuildContext context, int studentId) =>
    context.push('/teacher/students/$studentId');
