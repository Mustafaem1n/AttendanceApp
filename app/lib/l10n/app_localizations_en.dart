// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Yoklama';

  @override
  String get loginTitle => 'Sign In';

  @override
  String get loginSubtitle => 'Fast attendance with QR';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get themeLabel => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageLabel => 'Language';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get identifierLabel => 'Email or student number';

  @override
  String get passwordLabel => 'Password';

  @override
  String get passwordConfirmLabel => 'Confirm password';

  @override
  String get firstNameLabel => 'First name';

  @override
  String get lastNameLabel => 'Last name';

  @override
  String get studentNoLabel => 'Student number';

  @override
  String get emailLabel => 'Student email';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get noAccount => 'Don\'t have an account?';

  @override
  String get registerAction => 'Sign up';

  @override
  String get registerTitle => 'Student Sign Up';

  @override
  String get registerInfo =>
      'Your account is bound to the first device you sign in on. Changing devices requires teacher approval.';

  @override
  String get haveAccount => 'Already have an account?';

  @override
  String get validationRequired => 'This field is required';

  @override
  String get validationEmail => 'Enter a valid email';

  @override
  String get validationStudentNo => 'Letters and digits only, 3-32 characters';

  @override
  String get validationPasswordLength => 'Password must be at least 8 characters';

  @override
  String get validationPasswordMatch => 'Passwords do not match';

  @override
  String get deviceMismatchTitle => 'Different device';

  @override
  String get deviceMismatchBody =>
      'Your account is bound to another device. To sign in on this device, you need approval from your course teacher.';

  @override
  String get deviceMismatchReinstallHint =>
      'If you deleted and reinstalled the app, this device also counts as a new device.';

  @override
  String get backToLogin => 'Back to sign in';

  @override
  String homeWelcome(String name) {
    return 'Hello, $name';
  }

  @override
  String get roleStudent => 'Student';

  @override
  String get roleTeacher => 'Teacher';

  @override
  String get roleSuperAdmin => 'System administrator';

  @override
  String get profileLabel => 'Profile';

  @override
  String get logoutAction => 'Sign out';

  @override
  String get logoutConfirmBody => 'Your account stays bound to this device even after signing out.';

  @override
  String get cancel => 'Cancel';

  @override
  String get errorInvalidCredentials => 'Incorrect email/student number or password.';

  @override
  String get errorDeviceTaken =>
      'This device is bound to another student account. Only one student account can be used per device.';

  @override
  String get errorDeviceMismatch => 'Your account is bound to another device.';

  @override
  String get errorEmailTaken => 'An account with this email already exists.';

  @override
  String get errorStudentNoTaken => 'An account with this student number already exists.';

  @override
  String get errorPlatformNotAllowed => 'Students can only sign in from the mobile app.';

  @override
  String get errorAccountDisabled => 'Your account has been disabled.';

  @override
  String get errorSessionExpired => 'Your session has expired, please sign in again.';

  @override
  String get errorValidation => 'Please check the information you entered.';

  @override
  String get errorNetwork => 'Could not reach the server. Check your internet connection.';

  @override
  String get errorUnknown => 'An unexpected error occurred.';

  @override
  String get deviceRequestMessageLabel => 'Write a short note to your teacher';

  @override
  String get deviceRequestMessageHint => 'e.g. My phone broke, I got a new one.';

  @override
  String get deviceRequestSend => 'Send request';

  @override
  String get deviceRequestPendingTitle => 'Your request is pending';

  @override
  String get deviceRequestPendingBody =>
      'You can sign in on this device once your course teacher approves the request. This screen updates automatically.';

  @override
  String get deviceRequestApprovedTitle => 'Your request was approved';

  @override
  String get deviceRequestApprovedBody =>
      'You can now sign in on this device. Your session on the old device has been closed.';

  @override
  String get deviceRequestRejectedTitle => 'Your request was rejected';

  @override
  String get deviceRequestRejectedBody =>
      'Your teacher did not approve the request. You can update your note and send it again.';

  @override
  String get deviceRequestSendAgain => 'Send a new request';

  @override
  String get deviceRequestEditMessage => 'Edit message';

  @override
  String get deviceRequestYourMessage => 'Your message';

  @override
  String deviceRequestSentAt(String date) {
    return 'Sent: $date';
  }

  @override
  String get deviceRequestExpired =>
      'Your request session has expired. Sign in again to see the status.';

  @override
  String get deviceRequestPendingBanner => 'You have a pending device change request.';

  @override
  String get deviceRequestViewStatus => 'View status';

  @override
  String get refresh => 'Refresh';

  @override
  String get retry => 'Try again';

  @override
  String get deviceRequestsTitle => 'Device requests';

  @override
  String get deviceRequestsPending => 'Pending';

  @override
  String get deviceRequestsAll => 'All';

  @override
  String get deviceRequestsEmpty => 'No pending device requests.';

  @override
  String get deviceRequestsEmptyAll => 'No device requests yet.';

  @override
  String get oldDevice => 'Old device';

  @override
  String get newDevice => 'New device';

  @override
  String get noDevice => 'No bound device';

  @override
  String get approve => 'Approve';

  @override
  String get reject => 'Reject';

  @override
  String get approveConfirmTitle => 'Approve device change?';

  @override
  String approveConfirmBody(String name) {
    return '$name\'s session on the old device will be closed and the account will be bound to the new device.';
  }

  @override
  String get rejectConfirmTitle => 'Reject the request?';

  @override
  String get requestApproved => 'Request approved';

  @override
  String get requestRejected => 'Request rejected';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusApproved => 'Approved';

  @override
  String get statusRejected => 'Rejected';

  @override
  String decidedBy(String name, String date) {
    return '$name · $date';
  }

  @override
  String get errorDeviceRequestPending =>
      'The request you sent from this device is pending approval.';

  @override
  String get errorRequestAlreadyDecided => 'This request has already been decided.';

  @override
  String get errorNotFound => 'Record not found.';

  @override
  String get errorForbidden => 'You are not allowed to do this.';

  @override
  String get termNone => 'No active term';

  @override
  String get termNoneHint =>
      'The system administrator needs to activate a term before courses can be created.';

  @override
  String get takeAttendance => 'Take Attendance';

  @override
  String get joinAttendance => 'Join Attendance';

  @override
  String get noOpenSession => 'No open attendance right now';

  @override
  String get myCourses => 'My courses';

  @override
  String get addCourse => 'Add Course';

  @override
  String get newCourse => 'New course';

  @override
  String get editCourse => 'Edit course';

  @override
  String get addSection => 'Add section';

  @override
  String get editSection => 'Edit section';

  @override
  String get courseNameLabel => 'Course name';

  @override
  String get courseCodeLabel => 'Course code';

  @override
  String get courseCodeHint => 'e.g. MAT101';

  @override
  String get sectionLabel => 'Section';

  @override
  String get sectionHint => 'e.g. 1 — leave empty if none';

  @override
  String get classroomLabel => 'Classroom';

  @override
  String get classroomHint => 'e.g. B-204';

  @override
  String absenceLimitLabel(String pct) {
    return 'Absence limit: $pct%';
  }

  @override
  String get slotsLabel => 'Days and times';

  @override
  String get addSlot => 'Add day/time';

  @override
  String get removeSlot => 'Remove this row';

  @override
  String get dayLabel => 'Day';

  @override
  String get startLabel => 'Start';

  @override
  String get endLabel => 'End';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get validationCourseCode => 'Letters, digits or hyphen; 2-16 characters';

  @override
  String get validationTimeOrder => 'End time must be after start time';

  @override
  String get conflictTitle => 'You have another course at these times:';

  @override
  String get conflictSelf => 'The times in the form overlap each other';

  @override
  String get noSection => 'No section';

  @override
  String sectionName(String name) {
    return 'Section $name';
  }

  @override
  String studentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count students',
      one: '1 student',
      zero: 'No students',
    );
    return '$_temp0';
  }

  @override
  String get noCoursesTeacher => 'You have no courses yet. Start by adding your first course.';

  @override
  String get noCoursesStudent =>
      'You are not enrolled in any course yet. Search by course code to join.';

  @override
  String get scheduleEmptyDay => 'No classes on this day';

  @override
  String get deleteCourse => 'Delete course';

  @override
  String get deleteSection => 'Delete section';

  @override
  String deleteCourseConfirm(String code) {
    return 'Delete $code and all its sections? Sections that had students are archived instead of deleted.';
  }

  @override
  String get deleteSectionConfirm =>
      'Delete this section? If it had students it is archived instead and students are removed from the course.';

  @override
  String get resultDeleted => 'Deleted';

  @override
  String get resultArchived => 'Archived because it has history';

  @override
  String get students => 'Students';

  @override
  String get noStudents => 'No students in this section yet.';

  @override
  String get searchCourseHint => 'Course code (e.g. MAT101)';

  @override
  String get searchNoResults => 'No course found with this code.';

  @override
  String get searchMinChars => 'Type at least 2 characters of the course code to search.';

  @override
  String get join => 'Join';

  @override
  String get joined => 'Enrolled';

  @override
  String joinConfirm(String course) {
    return 'Do you want to join $course?';
  }

  @override
  String get joinedSnack => 'You joined the course';

  @override
  String get leaveCourse => 'Leave course';

  @override
  String leaveConfirm(String code) {
    return 'Do you want to leave $code? Your attendance history is kept.';
  }

  @override
  String get leftSnack => 'You left the course';

  @override
  String get otherSectionEnrolled =>
      'You are enrolled in another section of this course. To switch, leave it first from My courses.';

  @override
  String absenceLimitShort(String pct) {
    return 'Limit $pct%';
  }

  @override
  String get saved => 'Saved';

  @override
  String get termsTitle => 'Terms';

  @override
  String get teachersTitle => 'Teachers';

  @override
  String get newTerm => 'New term';

  @override
  String get editTerm => 'Edit term';

  @override
  String get termNameLabel => 'Term name';

  @override
  String get termNameHint => 'e.g. 2026-2027 Fall';

  @override
  String get startDateLabel => 'Start date';

  @override
  String get endDateLabel => 'End date';

  @override
  String get makeActive => 'Make active term';

  @override
  String get activeBadge => 'Active';

  @override
  String get noTerms => 'No terms yet. Create a term and make it active so courses can be opened.';

  @override
  String get newTeacher => 'New teacher';

  @override
  String get noTeachers => 'No teacher accounts yet.';

  @override
  String get teacherCreated => 'Teacher account created';

  @override
  String get teacherEmailLabel => 'Email';

  @override
  String get initialPasswordLabel => 'Temporary password';

  @override
  String get validationDateOrder => 'End date must be after start date';

  @override
  String get errorNoActiveTerm =>
      'No active term. The system administrator needs to activate a term.';

  @override
  String get errorScheduleConflict => 'You have another course at these times.';

  @override
  String get errorSectionNameTaken => 'A section with this name already exists in this course.';

  @override
  String get errorCourseCodeTaken => 'You already have a course with this code.';

  @override
  String get errorAlreadyEnrolled => 'You are already enrolled in a section of this course.';

  @override
  String get errorTermClosed => 'Courses of a past term cannot be changed.';

  @override
  String get errorTermNameTaken => 'A term with this name already exists.';

  @override
  String get errorSectionArchived => 'An archived section cannot be edited.';
}
