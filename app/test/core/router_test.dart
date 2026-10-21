import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yoklama/core/router.dart';
import 'package:yoklama/features/auth/user.dart';

import '../helpers.dart';

void main() {
  const loading = AsyncLoading<AppUser?>();
  const loggedOut = AsyncData<AppUser?>(null);
  AsyncValue<AppUser?> as(UserRole role) => AsyncData(testUser(role));

  test('Yüklenirken splash gösterilir', () {
    expect(authRedirect(loading, '/student'), '/splash');
    expect(authRedirect(loading, '/splash'), isNull);
  });

  test('Oturum yoksa yalnızca açık sayfalar', () {
    expect(authRedirect(loggedOut, '/splash'), '/login');
    expect(authRedirect(loggedOut, '/student'), '/login');
    for (final path in ['/login', '/register', '/device-request', '/settings']) {
      expect(authRedirect(loggedOut, path), isNull, reason: path);
    }
  });

  test('Giriş yapan kullanıcı rol ana sayfasına gider', () {
    expect(authRedirect(as(UserRole.student), '/login'), '/student');
    expect(authRedirect(as(UserRole.admin), '/splash'), '/teacher');
    expect(authRedirect(as(UserRole.superAdmin), '/login'), '/super');
  });

  test('Rol dışı alanlara erişim engellenir', () {
    expect(authRedirect(as(UserRole.student), '/teacher'), '/student');
    expect(authRedirect(as(UserRole.student), '/super'), '/student');
    expect(authRedirect(as(UserRole.admin), '/super'), '/teacher');
    expect(authRedirect(as(UserRole.admin), '/student'), '/teacher');
    expect(authRedirect(as(UserRole.superAdmin), '/teacher'), isNull);
    expect(authRedirect(as(UserRole.superAdmin), '/teacher/device-requests'), isNull);
    expect(authRedirect(as(UserRole.admin), '/teacher/device-requests'), isNull);
    expect(authRedirect(as(UserRole.student), '/teacher/device-requests'), '/student');
    expect(authRedirect(as(UserRole.student), '/student/add-course'), isNull);
    expect(authRedirect(as(UserRole.student), '/teacher/courses/1'), '/student');
    expect(authRedirect(as(UserRole.admin), '/teacher/courses/1/sections/2/edit'), isNull);
    expect(authRedirect(as(UserRole.admin), '/super/terms'), '/teacher');
    expect(authRedirect(as(UserRole.superAdmin), '/super/terms'), isNull);
    expect(authRedirect(as(UserRole.superAdmin), '/teacher/courses/new'), isNull);
    expect(authRedirect(as(UserRole.student), '/settings'), isNull);
  });
}
