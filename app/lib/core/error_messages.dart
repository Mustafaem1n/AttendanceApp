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
    'EMAIL_TAKEN' => errorEmailTaken,
    'STUDENT_NO_TAKEN' => errorStudentNoTaken,
    'PLATFORM_NOT_ALLOWED' => errorPlatformNotAllowed,
    'ACCOUNT_DISABLED' => errorAccountDisabled,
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
