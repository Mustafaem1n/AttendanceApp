import '../features/auth/user.dart';
import '../l10n/app_localizations.dart';
import 'api_error.dart';

extension ApiErrorL10n on AppLocalizations {
  String apiError(ApiException e) => switch (e.code) {
    'INVALID_CREDENTIALS' => errorInvalidCredentials,
    'DEVICE_TAKEN' => errorDeviceTaken,
    'DEVICE_MISMATCH' => errorDeviceMismatch,
    'DEVICE_REQUEST_PENDING' => errorDeviceRequestPending,
    'REQUEST_ALREADY_DECIDED' => errorRequestAlreadyDecided,
    'NOT_FOUND' => errorNotFound,
    'FORBIDDEN' => errorForbidden,
    'NO_ACTIVE_TERM' => errorNoActiveTerm,
    'SCHEDULE_CONFLICT' => errorScheduleConflict,
    'SECTION_NAME_TAKEN' => errorSectionNameTaken,
    'COURSE_CODE_TAKEN' => errorCourseCodeTaken,
    'ALREADY_ENROLLED' => errorAlreadyEnrolled,
    'TERM_CLOSED' => errorTermClosed,
    'TERM_NAME_TAKEN' => errorTermNameTaken,
    'SECTION_ARCHIVED' => errorSectionArchived,
    'QR_EXPIRED' => errorQrExpired,
    'QR_INVALID' => errorQrInvalid,
    'SESSION_CLOSED' => errorSessionClosed,
    'NOT_ENROLLED' => errorNotEnrolled,
    'OTHER_SECTION' => errorOtherSection,
    'ALREADY_MARKED' => errorAlreadyMarked,
    'SESSION_ALREADY_OPEN' => errorSessionAlreadyOpen,
    'RATE_LIMITED' => errorRateLimited,
    'LOGOUT_REQUIRED' => errorLogoutRequired,
    'WRONG_PASSWORD' => errorWrongPassword,
    'TRANSFER_ALREADY_APPROVED' => errorTransferAlreadyApproved,
    'SUPER_ADMIN_ONLY' => errorSuperAdminOnly,
    'INVALID_DATE_RANGE' => errorInvalidDateRange,
    'EMAIL_TAKEN' => errorEmailTaken,
    'STUDENT_NO_TAKEN' => errorStudentNoTaken,
    'PLATFORM_NOT_ALLOWED' => errorPlatformNotAllowed,
    'ACCOUNT_DISABLED' => errorAccountDisabled,
    'CANNOT_MANAGE_SELF' => errorCannotManageSelf,
    'ONLY_STUDENTS_DELETABLE' => errorOnlyStudentsDeletable,
    'SESSION_TOO_LONG' => errorSessionTooLong,
    'TEACHER_NOT_FOUND' => errorTeacherNotFound,
    'TOKEN_EXPIRED' || 'TOKEN_REVOKED' || 'TOKEN_INVALID' || 'UNAUTHORIZED' => errorSessionExpired,
    'VALIDATION_ERROR' => errorValidation,
    ApiException.network => errorNetwork,
    _ => errorUnknown,
  };

  String roleName(UserRole role) => switch (role) {
    UserRole.student => roleStudent,
    UserRole.admin => roleTeacher,
    UserRole.superAdmin => roleSuperAdmin,
  };
}
