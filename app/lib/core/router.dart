import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/accounts/users_screen.dart';
import '../features/attendance/qr_screen.dart';
import '../features/attendance/scan_screen.dart';
import '../features/attendance/start_session_screen.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/auth/user.dart';
import '../features/device_request/device_request_screen.dart';
import '../features/export/export_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/profile/device_transfer_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/student/add_course_screen.dart';
import '../features/student/attendance_summary_screen.dart';
import '../features/student/join_scan_screen.dart';
import '../features/student/course_attendance_screen.dart';
import '../features/student/student_home_screen.dart';
import '../features/super_admin/all_courses_screen.dart';
import '../features/super_admin/super_admin_home_screen.dart';
import '../features/super_admin/teachers_screen.dart';
import '../features/super_admin/terms_screen.dart';
import '../features/teacher/attendance_matrix_screen.dart';
import '../features/teacher/course_detail_screen.dart';
import '../features/teacher/course_split.dart';
import '../features/teacher/course_form_screen.dart';
import '../features/teacher/courses_screen.dart';
import '../features/teacher/device_requests_screen.dart';
import '../features/teacher/section_detail_screen.dart';
import '../features/teacher/session_detail_screen.dart';
import '../features/teacher/student_detail_screen.dart';
import '../features/teacher/teacher_home_screen.dart';
import '../shared/role_shell.dart';
import '../shared/schedule_tab_screen.dart';

/// Oturum açmadan erişilebilen sayfalar.
const _publicPaths = {'/login', '/register', '/device-request'};

/// Rol → erişebileceği yol önekleri.
const _roleAreas = {
  UserRole.student: ['/student'],
  UserRole.admin: ['/teacher'],
  UserRole.superAdmin: ['/super', '/teacher'],
};

int _id(GoRouterState state, String name) => int.parse(state.pathParameters[name]!);

final _rootKey = GlobalKey<NavigatorState>();

/// Geniş ekranda ders sayfalarını solda ders/şube ağacıyla gösterir.
Widget _split(GoRouterState state, Widget child) => CourseSplit(
  courseId: _id(state, 'courseId'),
  sectionId: state.pathParameters.containsKey('sectionId') ? _id(state, 'sectionId') : null,
  child: child,
);

/// Öğretmenin ders yönetimi ekranları (ana sayfa dalı altında).
final _courseRoutes = GoRoute(
  path: 'courses',
  builder: (_, _) => const CoursesScreen(),
  routes: [
    GoRoute(path: 'new', builder: (_, _) => const CourseFormScreen()),
    GoRoute(
      path: ':courseId',
      builder: (_, state) => _split(state, CourseDetailScreen(courseId: _id(state, 'courseId'))),
      routes: [
        GoRoute(
          path: 'export',
          builder: (_, state) => _split(state, ExportScreen(courseId: _id(state, 'courseId'))),
        ),
        GoRoute(
          path: 'matrix',
          builder: (_, state) => _split(
            state,
            AttendanceMatrixScreen(
              courseId: _id(state, 'courseId'),
              sectionId: int.tryParse(state.uri.queryParameters['section'] ?? ''),
            ),
          ),
        ),
        GoRoute(
          path: 'sections/new',
          builder: (_, state) => CourseFormScreen(courseId: _id(state, 'courseId')),
        ),
        GoRoute(
          path: 'sections/:sectionId',
          builder: (_, state) => _split(
            state,
            SectionDetailScreen(
              courseId: _id(state, 'courseId'),
              sectionId: _id(state, 'sectionId'),
            ),
          ),
        ),
        GoRoute(
          path: 'sections/:sectionId/sessions/:sessionId',
          builder: (_, state) => _split(
            state,
            SessionDetailScreen(
              sectionId: _id(state, 'sectionId'),
              sessionId: _id(state, 'sessionId'),
            ),
          ),
        ),
        GoRoute(
          path: 'sections/:sectionId/edit',
          builder: (_, state) => CourseFormScreen(
            courseId: _id(state, 'courseId'),
            sectionId: _id(state, 'sectionId'),
          ),
        ),
      ],
    ),
  ],
);

/// Rol kabuğu: telefonda alt bar (Ana sayfa · Ders programım · Profil), geniş ekranda
/// öğretmen/super admin için sol menü. İlk dal birden fazla kök yol taşıyabilir
/// (öğretmen + super admin sayfaları aynı dalda, sol menüden gidilir).
StatefulShellRoute _shell({
  required String root,
  required List<RouteBase> homeBranch,
  required bool teacher,
  required List<RouteBase> profileRoutes,
}) => StatefulShellRoute.indexedStack(
  builder: (_, state, shell) => RoleShell(shell: shell, location: state.uri.path),
  branches: [
    StatefulShellBranch(routes: homeBranch),
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: '$root/schedule',
          builder: (_, _) => ScheduleTabScreen(teacher: teacher),
        ),
      ],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: '$root/profile',
          builder: (_, _) => const ProfileScreen(),
          routes: profileRoutes,
        ),
      ],
    ),
  ],
);

final routerProvider = Provider<GoRouter>((ref) {
  // Oturum durumu değişince yönlendirmeyi yeniden değerlendir.
  final refresh = ValueNotifier(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) => authRedirect(ref.read(authControllerProvider), state.uri.path),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/device-request',
        builder: (_, state) => DeviceRequestScreen(token: state.extra as String?),
      ),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),

      // Tam ekran (alt bar yok): kamera, yoklama başlatma ve QR ekranı
      GoRoute(path: '/student/scan', builder: (_, _) => const ScanScreen()),
      GoRoute(path: '/student/join-scan', builder: (_, _) => const JoinScanScreen()),
      GoRoute(path: '/teacher/attendance', builder: (_, _) => const StartSessionScreen()),
      GoRoute(
        path: '/teacher/sessions/:sessionId',
        builder: (_, state) => QrScreen(sessionId: _id(state, 'sessionId')),
      ),

      _shell(
        root: '/student',
        teacher: false,
        homeBranch: [
          GoRoute(
            path: '/student',
            builder: (_, _) => const StudentHomeScreen(),
            routes: [
              GoRoute(
                path: 'courses/:courseId',
                builder: (_, state) => CourseAttendanceScreen(courseId: _id(state, 'courseId')),
              ),
              GoRoute(path: 'add-course', builder: (_, _) => const AddCourseScreen()),
              GoRoute(path: 'attendance', builder: (_, _) => const AttendanceSummaryScreen()),
            ],
          ),
        ],
        profileRoutes: [
          GoRoute(path: 'device-transfer', builder: (_, _) => const DeviceTransferScreen()),
        ],
      ),
      _shell(
        root: '/teacher',
        teacher: true,
        homeBranch: [
          GoRoute(
            path: '/teacher',
            builder: (_, _) => const TeacherHomeScreen(),
            routes: [
              _courseRoutes,
              GoRoute(path: 'requests', builder: (_, _) => const DeviceRequestsScreen()),
              GoRoute(
                path: 'students/:studentId',
                builder: (_, state) => StudentDetailScreen(studentId: _id(state, 'studentId')),
              ),
            ],
          ),
          GoRoute(
            path: '/super',
            builder: (_, _) => const SuperAdminHomeScreen(),
            routes: [
              GoRoute(path: 'terms', builder: (_, _) => const TermsScreen()),
              GoRoute(path: 'teachers', builder: (_, _) => const TeachersScreen()),
              GoRoute(path: 'users', builder: (_, _) => const UsersScreen()),
              GoRoute(path: 'courses', builder: (_, _) => const AllCoursesScreen()),
              GoRoute(path: 'device-requests', builder: (_, _) => const DeviceRequestsScreen()),
            ],
          ),
        ],
        profileRoutes: [GoRoute(path: 'requests', builder: (_, _) => const DeviceRequestsScreen())],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Rol bazlı yönlendirme kuralları (test edilebilir olsun diye ayrı).
@visibleForTesting
String? authRedirect(AsyncValue<AppUser?> auth, String path) {
  if (auth.isLoading && !auth.hasValue) return path == '/splash' ? null : '/splash';

  final user = auth.value;
  if (user == null) {
    if (_publicPaths.contains(path) || path == '/settings') return null;
    return '/login';
  }

  if (path == '/splash' || _publicPaths.contains(path)) return user.role.homePath;
  if (path == '/settings' || path == '/notifications') return null;
  final allowed = _roleAreas[user.role]!.any((prefix) => path.startsWith(prefix));
  return allowed ? null : user.role.homePath;
}
