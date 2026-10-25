// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Attendance Control';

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

  @override
  String get startAttendanceTitle => 'Start attendance';

  @override
  String get openSessionExists => 'You have an open attendance';

  @override
  String get backToQr => 'Back to QR screen';

  @override
  String get detectedCourse => 'Your current class';

  @override
  String get noMatchHint =>
      'No class in your schedule right now. Choose the section to take attendance for.';

  @override
  String get multipleMatchHint =>
      'More than one class matched. Choose the section to take attendance for.';

  @override
  String get change => 'Change';

  @override
  String get chooseSection => 'Choose section';

  @override
  String get durationQuestion => 'How many minutes should attendance stay open?';

  @override
  String minutesShort(int n) {
    return '$n min';
  }

  @override
  String get custom => 'Custom';

  @override
  String get customDurationTitle => 'Duration (minutes)';

  @override
  String get validationDuration => 'Enter a number between 1 and 180';

  @override
  String get start => 'Start';

  @override
  String presentOf(int present, int total) {
    return '$present / $total joined';
  }

  @override
  String remaining(String time) {
    return '$time left';
  }

  @override
  String get finish => 'Finish';

  @override
  String get finishConfirmTitle => 'Finish attendance?';

  @override
  String get finishConfirmBody => 'Students who did not join will be recorded as \"Absent\".';

  @override
  String get projection => 'Full screen';

  @override
  String get exitProjection => 'Exit full screen';

  @override
  String get participantsTitle => 'Joined';

  @override
  String get noParticipantsYet => 'No one has joined yet';

  @override
  String get liveDisconnected => 'Live connection lost, reconnecting…';

  @override
  String get sessionClosedTitle => 'Attendance closed';

  @override
  String sessionClosedSummary(int present, int absent) {
    return '$present students joined, $absent were absent.';
  }

  @override
  String get backToHome => 'Back to home';

  @override
  String activeSessionCaption(String course) {
    return '$course attendance is open';
  }

  @override
  String get alreadyJoinedCaption => 'You joined this attendance ✓';

  @override
  String get scanTitle => 'Scan QR';

  @override
  String get scanHint => 'Fit the QR code on the board inside the frame';

  @override
  String get torch => 'Flash';

  @override
  String get cameraDenied =>
      'Camera permission was denied. Enable camera access in settings to scan QR codes.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get cameraError => 'Could not open the camera.';

  @override
  String scanSuccess(String course) {
    return 'You joined $course attendance';
  }

  @override
  String get scanAgain => 'Scan again';

  @override
  String get errorQrExpired => 'The QR code has expired, scan again.';

  @override
  String get errorQrInvalid => 'This is not an attendance QR code.';

  @override
  String get errorSessionClosed => 'This attendance is closed.';

  @override
  String get errorNotEnrolled => 'You are not enrolled in this course.';

  @override
  String get errorAlreadyMarked => 'You already joined this attendance.';

  @override
  String get errorSessionAlreadyOpen => 'There is already an open attendance for this section.';

  @override
  String get errorRateLimited => 'Too many attempts. Please wait a moment and try again.';

  @override
  String get errorScanDevice => 'Unauthorized device: your account is bound to another device.';

  @override
  String absenceUsage(int absent, int limit) {
    return '$absent / $limit absences';
  }

  @override
  String remainingRights(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n absences left',
      one: '1 absence left',
      zero: 'No absences left',
    );
    return '$_temp0';
  }

  @override
  String overLimit(int n) {
    return 'Limit exceeded ($n over)';
  }

  @override
  String get statTotal => 'Sessions';

  @override
  String get statPresent => 'Present';

  @override
  String get statAbsent => 'Absent';

  @override
  String get statRemaining => 'Left';

  @override
  String get notYet => 'Not scanned';

  @override
  String get sessionHistory => 'Session history';

  @override
  String get noSessionsYet => 'No attendance taken yet.';

  @override
  String editedBy(String name) {
    return 'Changed by $name';
  }

  @override
  String get manualBadge => 'edited';

  @override
  String get tabSessions => 'Sessions';

  @override
  String get participationRate => 'Participation rate';

  @override
  String get sessionOpenBadge => 'Open';

  @override
  String get tapToToggle => 'Tap a student to change their status.';

  @override
  String markedPresent(String name) {
    return '$name: marked present';
  }

  @override
  String markedAbsent(String name) {
    return '$name: marked absent';
  }

  @override
  String get undo => 'Undo';

  @override
  String get absenceLimitField => 'Absence allowance (optional)';

  @override
  String get absenceLimitHint => 'e.g. 4 — leave empty for no limit';

  @override
  String get absenceLimitHelper =>
      'Every attendance you open counts as 1 session; each absence uses 1.';

  @override
  String get validationAbsenceLimit => 'Enter a number between 0 and 500';

  @override
  String absenceLimitInfo(int n) {
    return 'Absence allowance: $n';
  }

  @override
  String get noAbsenceLimit => 'No absence limit';

  @override
  String absenceCountOnly(int absent, int held) {
    return '$absent absences · $held sessions';
  }

  @override
  String studentLimitInfo(int n) {
    return 'You may miss $n sessions in this course. Each attendance you miss uses 1.';
  }

  @override
  String get studentNoLimitInfo =>
      'This course has no absence limit; missed attendances are still recorded.';

  @override
  String get navHome => 'Home';

  @override
  String get navSchedule => 'My schedule';

  @override
  String get navProfile => 'Profile';

  @override
  String get today => 'Today';

  @override
  String get accountSection => 'Account';

  @override
  String get appearanceSection => 'Appearance';

  @override
  String get changeEmail => 'Change email';

  @override
  String get changePassword => 'Change password';

  @override
  String get currentPasswordLabel => 'Current password';

  @override
  String get newPasswordLabel => 'New password';

  @override
  String get newEmailLabel => 'New email';

  @override
  String get emailChanged => 'Your email was updated';

  @override
  String get passwordChanged => 'Your password was updated. Sessions on other devices were closed.';

  @override
  String get deviceTransferTitle => 'Device change request';

  @override
  String get deviceTransferInfo =>
      'If you are switching to a new phone, write the reason. If the system administrator approves, sign out on this device first, then sign in once on your new device. Your account can only be open on one device at a time.';

  @override
  String get deviceTransferReasonLabel => 'Reason';

  @override
  String get deviceTransferReasonHint => 'e.g. I got a new phone and won\'t use the old one.';

  @override
  String get deviceTransferSend => 'Send request';

  @override
  String get deviceTransferUpdate => 'Update reason';

  @override
  String get deviceTransferSent => 'Your request was sent to the system administrator';

  @override
  String get transferPending => 'Your request is pending';

  @override
  String get transferPendingBody =>
      'You will see it here once the system administrator approves. You can update the reason if you like.';

  @override
  String get transferApproved => 'Your request was approved';

  @override
  String get transferApprovedBody =>
      'Sign out on this device first, then sign in on your new device. The permission can only be used once.';

  @override
  String get logoutNow => 'Sign out on this device';

  @override
  String get transferUsed => 'Device change completed';

  @override
  String transferUsedBody(String device) {
    return 'Your account was moved to $device.';
  }

  @override
  String get transferRejected => 'Your request was rejected';

  @override
  String get transferRejectedBody => 'You can send a new request with a new reason.';

  @override
  String get requestsTitle => 'Requests';

  @override
  String get kindTransfer => 'Device change permission';

  @override
  String get kindNewDevice => 'Sign-in from new device';

  @override
  String get newDeviceNotYet => 'Known once the student uses the permission';

  @override
  String approveTransferBody(String name) {
    return '$name will get a one-time permission to sign in from another device. They can sign in on the new device after signing out on the current one.';
  }

  @override
  String get transferUsedAt => 'Permission used';

  @override
  String get errorLogoutRequired =>
      'To sign in on a new device, sign out on your old device first.';

  @override
  String get errorWrongPassword => 'Current password is incorrect.';

  @override
  String get errorTransferAlreadyApproved =>
      'You already have an approved permission you haven\'t used yet.';

  @override
  String get superAdminDecides =>
      'The system administrator decides on this request; you can only view it.';

  @override
  String get errorSuperAdminOnly => 'Only the system administrator can decide on this request.';

  @override
  String get exportTitle => 'Export';

  @override
  String get exportScope => 'Scope';

  @override
  String get allSections => 'All sections';

  @override
  String get dateRange => 'Date range';

  @override
  String get wholeTerm => 'Whole term';

  @override
  String get formatLabel => 'Format';

  @override
  String get formatXlsx => 'Excel (XLSX)';

  @override
  String get formatCsv => 'CSV';

  @override
  String get exportAction => 'Export';

  @override
  String exportReady(String name) {
    return 'File ready: $name';
  }

  @override
  String get exportInfo =>
      'Students in rows, closed attendances in columns: + present, − absent. Cells are colored green/red in Excel.';

  @override
  String get errorInvalidDateRange => 'Start date cannot be after the end date.';

  @override
  String get usersTitle => 'Users';

  @override
  String get usersSearchHint => 'Name, email or student number';

  @override
  String get usersNoResults => 'No matching users.';

  @override
  String get filterAll => 'All';

  @override
  String get accountDisabledBadge => 'Disabled';

  @override
  String get resetPassword => 'Reset password';

  @override
  String resetPasswordConfirm(String name) {
    return 'Create a temporary password for $name?';
  }

  @override
  String get resetPasswordBody =>
      'The current password stops working and sessions on all devices are signed out. The device binding does not change.';

  @override
  String get tempPasswordTitle => 'Temporary password';

  @override
  String tempPasswordInfo(String name) {
    return 'This password is shown only now. Share it with $name; after signing in they should set their own password in Profile.';
  }

  @override
  String get copy => 'Copy';

  @override
  String get copied => 'Copied';

  @override
  String get done => 'Done';

  @override
  String get disableAccount => 'Disable account';

  @override
  String get enableAccount => 'Enable account';

  @override
  String disableAccountConfirm(String name) {
    return '$name will not be able to sign in and open sessions will be closed. Courses and attendance history are kept; the account can be enabled again.';
  }

  @override
  String get accountDisabledDone => 'Account disabled';

  @override
  String get accountEnabledDone => 'Account enabled';

  @override
  String get errorCannotManageSelf => 'Use Profile for your own account.';

  @override
  String get deleteStudent => 'Delete student';

  @override
  String deleteStudentConfirm(String name) {
    return 'Permanently delete $name?';
  }

  @override
  String get deleteStudentBody =>
      'The student\'s account, all attendance records, enrollments, devices and requests are deleted. This cannot be undone; to only close the account, use \"Disable account\".';

  @override
  String get studentDeleted => 'Student deleted';

  @override
  String get errorOnlyStudentsDeletable =>
      'Teacher accounts are not deleted; disable them instead.';

  @override
  String get navOverview => 'Overview';

  @override
  String get dashboardOpenSessions => 'Open sessions';

  @override
  String get dashboardToday => 'Today\'s classes';

  @override
  String get dashboardNoClassesToday => 'No classes on your schedule today.';

  @override
  String get dashboardNow => 'Now';

  @override
  String get dashboardNext => 'Next';

  @override
  String get dashboardDone => 'Done';

  @override
  String get dashboardAtRisk => 'Absence risk';

  @override
  String get dashboardNoAtRisk => 'No students are running out of absences.';

  @override
  String get dashboardRecent => 'Recent sessions';

  @override
  String get dashboardNoRecent =>
      'No closed sessions yet. Attendance appears here after your first session.';

  @override
  String get dashboardParticipation => 'Attendance rate';

  @override
  String get statsActiveTerm => 'Active term';

  @override
  String get statsTeachers => 'Teachers';

  @override
  String get statsStudents => 'Students';

  @override
  String get statsCourses => 'Courses (this term)';

  @override
  String get statsSessionsToday => 'Sessions today';

  @override
  String get statsOpenSessions => 'Open sessions';

  @override
  String get statsPendingRequests => 'Pending requests';

  @override
  String get statsDisabled => 'Disabled accounts';

  @override
  String get systemOverview => 'System overview';

  @override
  String get viewAll => 'View all';

  @override
  String get createTerm => 'Create term';

  @override
  String get termNoneHintTeacher =>
      'The system administrator needs to activate a term before you can add courses.';

  @override
  String get studentsSearchHint => 'Search by name or number';

  @override
  String get onlyAtRisk => 'At risk only';

  @override
  String get colStudent => 'Student';

  @override
  String get colStudentNo => 'Number';

  @override
  String get colEmail => 'Email';

  @override
  String get colRole => 'Role';

  @override
  String get colStatus => 'Status';

  @override
  String get attendanceTable => 'Attendance table';

  @override
  String get matrixEmpty => 'No closed sessions yet. The table fills in after the first session.';

  @override
  String get matrixHint =>
      'Click a cell to switch Present ↔ Absent. Changes are saved and can be undone.';

  @override
  String get matrixNotInSection => 'Not in the section for this session';

  @override
  String noStudentsHint(String code) {
    return 'Students join this section by searching for $code in the app.';
  }

  @override
  String get noMatchingStudents => 'No students match the filter.';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String bulkDisableConfirm(int count) {
    return 'Disable $count accounts?';
  }

  @override
  String bulkDone(int count) {
    return '$count accounts updated';
  }

  @override
  String get previousPage => 'Previous page';

  @override
  String get nextPage => 'Next page';

  @override
  String pageLabel(int page) {
    return 'Page $page';
  }

  @override
  String get extendTime => 'Extend time';

  @override
  String extendBy(int minutes) {
    return '+$minutes min';
  }

  @override
  String sessionExtended(int minutes) {
    return 'Extended by $minutes minutes';
  }

  @override
  String get notScannedYet => 'Not yet present';

  @override
  String get markPresent => 'Mark present';

  @override
  String get everyonePresent => 'Everyone is present.';

  @override
  String get shortcutsHint => 'Shortcuts: F full screen · + extend 5 min · Esc exit full screen';

  @override
  String get errorSessionTooLong => 'A session can last at most 4 hours.';

  @override
  String get emptyRequestsHint =>
      'When students want to sign in from a new phone, their requests appear here.';

  @override
  String get noSessionsHint =>
      'Take the first attendance for this section; sessions and attendance are listed here.';

  @override
  String get noTeachersHint =>
      'Teachers cannot sign up themselves; create their accounts here and share the sign-in details.';

  @override
  String get loading => 'Loading';

  @override
  String get allCoursesTitle => 'All courses';

  @override
  String get colTeacher => 'Teacher';

  @override
  String get colCourse => 'Course';

  @override
  String get colSections => 'Sections';

  @override
  String get allTeachers => 'All teachers';

  @override
  String get searchCoursesHint => 'Course code or name';

  @override
  String get noCoursesInTerm => 'No courses in this term.';

  @override
  String get transferCourse => 'Transfer';

  @override
  String transferCourseTitle(String code) {
    return 'Transfer $code';
  }

  @override
  String get transferCourseBody =>
      'The course moves to the selected teacher with its sections, students and attendance history. The previous teacher will no longer see it.';

  @override
  String get selectTeacher => 'New teacher';

  @override
  String courseTransferred(String code, String name) {
    return '$code was transferred to $name';
  }

  @override
  String get errorTeacherNotFound => 'Teacher not found or the account is disabled.';

  @override
  String get studentCoursesTitle => 'Courses this term';

  @override
  String get studentNoCourses => 'Not enrolled in any course you can see this term.';

  @override
  String get devicesTitle => 'Devices';

  @override
  String deviceBoundAt(String date) {
    return 'Bound: $date';
  }

  @override
  String deviceRevokedAt(String date) {
    return 'Released: $date';
  }

  @override
  String get openStudent => 'Open student';

  @override
  String activeSessionBanner(String course) {
    return '$course attendance is open';
  }

  @override
  String get joinNow => 'Join now';

  @override
  String get classNow => 'Class in progress';

  @override
  String get classNext => 'Next class';

  @override
  String get classTomorrow => 'Tomorrow';

  @override
  String minutesLeft(String time) {
    return '$time left';
  }

  @override
  String startsIn(String time) {
    return 'in $time';
  }

  @override
  String durationHM(int h, int m) {
    return '$h h $m min';
  }

  @override
  String durationM(int m) {
    return '$m min';
  }

  @override
  String riskOneLeft(String course) {
    return '$course: you have 1 absence left';
  }

  @override
  String riskExhausted(String course) {
    return '$course: no absences left';
  }

  @override
  String riskOver(String course, int n) {
    return '$course: you are $n over the absence limit';
  }

  @override
  String get riskHint => 'Make sure to attend the remaining classes.';

  @override
  String get attendanceSummaryTitle => 'Attendance summary';

  @override
  String get overallAttendance => 'Overall attendance';

  @override
  String sessionsCount(int n) {
    return '$n sessions';
  }

  @override
  String get calendarTitle => 'Calendar';

  @override
  String get calendarMixed => 'Attended some';

  @override
  String get joinWithQr => 'Join with QR';

  @override
  String get joinQrTitle => 'Course join QR';

  @override
  String get joinQrHint =>
      'Students join this section by tapping Add course → Join with QR in the app and scanning this code.';

  @override
  String get scanJoinTitle => 'Scan the join QR';

  @override
  String get joinQrInvalid => 'This is not a course join QR.';

  @override
  String get joinQrNotFound => 'The section in this QR is no longer open.';

  @override
  String get joinQrInAttendance =>
      'This is a course join QR. To join the course, use Add course → Join with QR.';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsEmpty => 'No notifications yet.';

  @override
  String get notificationsHint =>
      'Attendance starts, absence warnings and request results are listed here.';

  @override
  String get forgotPassword => 'Forgot password';

  @override
  String get forgotPasswordTitle => 'Forgot your password?';

  @override
  String get forgotPasswordBody =>
      'Your course teacher or the system administrator can reset your password and give you a temporary one. After signing in, set your own password in Profile → Change password.\n\nIf you are a teacher, contact the system administrator.';

  @override
  String get notificationsSection => 'Notifications';

  @override
  String get remindersTitle => 'Class reminders';

  @override
  String get remindersSubtitle => 'Notify me 10 minutes before each class';

  @override
  String get remindersDenied =>
      'Notification permission was denied. You can enable it in your phone settings.';

  @override
  String reminderTitle(String course) {
    return '$course starts in 10 minutes';
  }

  @override
  String reminderBody(String time, String place) {
    return '$time · $place';
  }

  @override
  String get errorOtherSection =>
      'You are enrolled in another section of this course. Join your own section\'s attendance.';

  @override
  String scanEnrolledSuccess(String course) {
    return 'You joined $course and your attendance was recorded';
  }

  @override
  String scanBackfilledAbsences(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n earlier sessions were recorded as absent',
      one: '1 earlier session was recorded as absent',
    );
    return '$_temp0';
  }

  @override
  String get qrAutoEnrollLabel => 'Auto-enroll via QR';

  @override
  String get qrAutoEnrollHelper =>
      'Students who aren\'t enrolled are added to the course when they scan the attendance QR; earlier sessions count as absences.';

  @override
  String get qrAutoEnrollOn => 'Auto-enroll via QR: on';

  @override
  String get qrAutoEnrollOff => 'Auto-enroll via QR: off';
}
