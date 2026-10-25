import '../../features/auth/user.dart';

/// Bildirime dokununca gidilecek ekran (sunucudaki `data.type`, backend/app/services/notify.py).
String? pathForNotification(Map<String, dynamic> data, AppUser? user) {
  final role = user?.role;
  return switch (data['type']) {
    'session_started' when role == UserRole.student => '/student/scan',
    // Yerel ders hatırlatıcısı (core/reminders.dart)
    'class_reminder' when role == UserRole.student =>
      data['course_id'] == null ? '/student' : '/student/courses/${data['course_id']}',
    'absence_one_left' || 'absence_exceeded' when role == UserRole.student =>
      data['course_id'] == null ? '/student' : '/student/courses/${data['course_id']}',
    'device_request' when role == UserRole.superAdmin => '/super/device-requests',
    'device_request' when role == UserRole.admin => '/teacher/profile/requests',
    // İzin talebinin sonucu mevcut cihazda; yeni cihaz talebinin sonucu henüz giriş
    // yapamamış yeni cihazda görülür.
    'device_request_approved' || 'device_request_rejected'
        when data['request_kind'] == 'transfer' && role == UserRole.student =>
      '/student/profile/device-transfer',
    'device_request_approved' => '/login',
    'device_request_rejected' => '/device-request',
    _ => null,
  };
}
