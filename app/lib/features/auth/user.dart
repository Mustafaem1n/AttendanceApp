enum UserRole {
  superAdmin('super_admin'),
  admin('admin'),
  student('student');

  const UserRole(this.value);
  final String value;

  static UserRole parse(String value) => values.firstWhere((r) => r.value == value);

  /// Rolün ana sayfası.
  String get homePath => switch (this) {
    UserRole.superAdmin => '/super',
    UserRole.admin => '/teacher',
    UserRole.student => '/student',
  };
}

class AppUser {
  const AppUser({
    required this.id,
    required this.role,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.studentNo,
    this.locale = 'tr',
    this.isActive = true,
  });

  final int id;
  final UserRole role;
  final String firstName;
  final String lastName;
  final String email;
  final String? studentNo;
  final String locale;

  /// Yalnızca yönetim listelerinde gelir (super admin).
  final bool isActive;

  String get fullName => '$firstName $lastName';

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as int,
    role: UserRole.parse(json['role'] as String),
    firstName: json['first_name'] as String,
    lastName: json['last_name'] as String,
    email: json['email'] as String,
    studentNo: json['student_no'] as String?,
    locale: json['locale'] as String? ?? 'tr',
    isActive: json['is_active'] as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role.value,
    'first_name': firstName,
    'last_name': lastName,
    'email': email,
    'student_no': studentNo,
    'locale': locale,
  };
}
