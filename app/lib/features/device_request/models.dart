/// Yeni cihazdan giriş (DEVICE_MISMATCH sonrası) veya mevcut cihazdan önceden izin.
enum DeviceRequestKind {
  newDevice('new_device'),
  transfer('transfer');

  const DeviceRequestKind(this.value);
  final String value;

  static DeviceRequestKind parse(String v) => values.firstWhere((k) => k.value == v);
}

enum DeviceRequestStatus {
  pending,
  approved,
  rejected;

  static DeviceRequestStatus parse(String value) => values.byName(value);
}

class DeviceSummary {
  const DeviceSummary({required this.platform, this.model});

  final String platform;
  final String? model;

  /// "iPhone 17 (iOS)" gibi okunur ad.
  String get label {
    final os = switch (platform) {
      'android' => 'Android',
      'ios' => 'iOS',
      _ => platform,
    };
    return model == null || model!.isEmpty ? os : '$model ($os)';
  }

  factory DeviceSummary.fromJson(Map<String, dynamic> json) =>
      DeviceSummary(platform: json['platform'] as String, model: json['model'] as String?);
}

DateTime _date(Object? v) => DateTime.parse(v! as String).toLocal();
DateTime? _dateOrNull(Object? v) => v == null ? null : _date(v);

/// Öğrencinin kendi talebi.
class MyDeviceRequest {
  const MyDeviceRequest({
    required this.id,
    required this.status,
    required this.message,
    required this.createdAt,
    this.kind = DeviceRequestKind.newDevice,
    this.newDevice,
    this.decidedAt,
    this.usedAt,
  });

  final int id;
  final DeviceRequestKind kind;
  final DeviceRequestStatus status;
  final String message;

  /// İzin talebinde, izin kullanılana kadar yok.
  final DeviceSummary? newDevice;
  final DateTime createdAt;
  final DateTime? decidedAt;

  /// İzin (tek seferlik) kullanıldı mı.
  final DateTime? usedAt;

  factory MyDeviceRequest.fromJson(Map<String, dynamic> json) => MyDeviceRequest(
    id: json['id'] as int,
    status: DeviceRequestStatus.parse(json['status'] as String),
    message: json['message'] as String,
    kind: DeviceRequestKind.parse(json['kind'] as String? ?? 'new_device'),
    newDevice: json['new_device'] == null
        ? null
        : DeviceSummary.fromJson(json['new_device'] as Map<String, dynamic>),
    createdAt: _date(json['created_at']),
    decidedAt: _dateOrNull(json['decided_at']),
    usedAt: _dateOrNull(json['used_at']),
  );
}

class RequestStudent {
  const RequestStudent({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.studentNo,
  });

  final int id;
  final String firstName;
  final String lastName;
  final String email;
  final String? studentNo;

  String get fullName => '$firstName $lastName';

  factory RequestStudent.fromJson(Map<String, dynamic> json) => RequestStudent(
    id: json['id'] as int,
    firstName: json['first_name'] as String,
    lastName: json['last_name'] as String,
    email: json['email'] as String,
    studentNo: json['student_no'] as String?,
  );
}

/// Öğretmenin gördüğü talep.
class AdminDeviceRequest {
  const AdminDeviceRequest({
    required this.id,
    required this.status,
    required this.message,
    required this.student,
    required this.createdAt,
    this.kind = DeviceRequestKind.newDevice,
    this.newDevice,
    this.usedAt,
    this.canDecide = true,
    this.oldDevice,
    this.decidedAt,
    this.decidedByName,
  });

  final int id;
  final DeviceRequestStatus status;
  final String message;
  final RequestStudent student;
  final DeviceRequestKind kind;
  final DeviceSummary? oldDevice;

  /// İzin talebinde, öğrenci izni kullanana kadar yok.
  final DeviceSummary? newDevice;
  final DateTime? usedAt;

  /// İzin talebine yalnızca super admin karar verir; öğretmen yalnızca görür.
  final bool canDecide;
  final DateTime createdAt;
  final DateTime? decidedAt;
  final String? decidedByName;

  factory AdminDeviceRequest.fromJson(Map<String, dynamic> json) => AdminDeviceRequest(
    id: json['id'] as int,
    status: DeviceRequestStatus.parse(json['status'] as String),
    message: json['message'] as String,
    student: RequestStudent.fromJson(json['student'] as Map<String, dynamic>),
    oldDevice: json['old_device'] == null
        ? null
        : DeviceSummary.fromJson(json['old_device'] as Map<String, dynamic>),
    kind: DeviceRequestKind.parse(json['kind'] as String? ?? 'new_device'),
    newDevice: json['new_device'] == null
        ? null
        : DeviceSummary.fromJson(json['new_device'] as Map<String, dynamic>),
    usedAt: _dateOrNull(json['used_at']),
    canDecide: json['can_decide'] as bool? ?? true,
    createdAt: _date(json['created_at']),
    decidedAt: _dateOrNull(json['decided_at']),
    decidedByName: json['decided_by_name'] as String?,
  );
}
