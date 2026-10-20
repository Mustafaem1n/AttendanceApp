import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('tr')];

  /// No description provided for @appTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yoklama'**
  String get appTitle;

  /// No description provided for @loginTitle.
  ///
  /// In tr, this message translates to:
  /// **'Giriş Yap'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'QR ile hızlı yoklama'**
  String get loginSubtitle;

  /// No description provided for @settingsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlar'**
  String get settingsTitle;

  /// No description provided for @themeLabel.
  ///
  /// In tr, this message translates to:
  /// **'Tema'**
  String get themeLabel;

  /// No description provided for @themeSystem.
  ///
  /// In tr, this message translates to:
  /// **'Sistem'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In tr, this message translates to:
  /// **'Koyu'**
  String get themeDark;

  /// No description provided for @languageLabel.
  ///
  /// In tr, this message translates to:
  /// **'Dil'**
  String get languageLabel;

  /// No description provided for @comingSoon.
  ///
  /// In tr, this message translates to:
  /// **'Yakında'**
  String get comingSoon;

  /// No description provided for @identifierLabel.
  ///
  /// In tr, this message translates to:
  /// **'E-posta veya öğrenci no'**
  String get identifierLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In tr, this message translates to:
  /// **'Şifre'**
  String get passwordLabel;

  /// No description provided for @passwordConfirmLabel.
  ///
  /// In tr, this message translates to:
  /// **'Şifre (tekrar)'**
  String get passwordConfirmLabel;

  /// No description provided for @firstNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get firstNameLabel;

  /// No description provided for @lastNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Soyad'**
  String get lastNameLabel;

  /// No description provided for @studentNoLabel.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenci no'**
  String get studentNoLabel;

  /// No description provided for @emailLabel.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenci e-postası'**
  String get emailLabel;

  /// No description provided for @showPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi göster'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi gizle'**
  String get hidePassword;

  /// No description provided for @noAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın yok mu?'**
  String get noAccount;

  /// No description provided for @registerAction.
  ///
  /// In tr, this message translates to:
  /// **'Kayıt ol'**
  String get registerAction;

  /// No description provided for @registerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenci Kaydı'**
  String get registerTitle;

  /// No description provided for @registerInfo.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın, giriş yaptığın ilk cihaza bağlanır. Cihaz değiştirmek için öğretmen onayı gerekir.'**
  String get registerInfo;

  /// No description provided for @haveAccount.
  ///
  /// In tr, this message translates to:
  /// **'Zaten hesabın var mı?'**
  String get haveAccount;

  /// No description provided for @validationRequired.
  ///
  /// In tr, this message translates to:
  /// **'Bu alan zorunlu'**
  String get validationRequired;

  /// No description provided for @validationEmail.
  ///
  /// In tr, this message translates to:
  /// **'Geçerli bir e-posta gir'**
  String get validationEmail;

  /// No description provided for @validationStudentNo.
  ///
  /// In tr, this message translates to:
  /// **'Yalnızca harf ve rakam, 3-32 karakter'**
  String get validationStudentNo;

  /// No description provided for @validationPasswordLength.
  ///
  /// In tr, this message translates to:
  /// **'Şifre en az 8 karakter olmalı'**
  String get validationPasswordLength;

  /// No description provided for @validationPasswordMatch.
  ///
  /// In tr, this message translates to:
  /// **'Şifreler eşleşmiyor'**
  String get validationPasswordMatch;

  /// No description provided for @deviceMismatchTitle.
  ///
  /// In tr, this message translates to:
  /// **'Farklı cihaz'**
  String get deviceMismatchTitle;

  /// No description provided for @deviceMismatchBody.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın başka bir cihaza bağlı. Bu cihazdan giriş yapabilmek için dersinin öğretmeninden onay istemelisin.'**
  String get deviceMismatchBody;

  /// No description provided for @deviceMismatchReinstallHint.
  ///
  /// In tr, this message translates to:
  /// **'Uygulamayı silip yeniden yüklediysen bu cihaz da yeni cihaz sayılır.'**
  String get deviceMismatchReinstallHint;

  /// No description provided for @backToLogin.
  ///
  /// In tr, this message translates to:
  /// **'Girişe dön'**
  String get backToLogin;

  /// No description provided for @homeWelcome.
  ///
  /// In tr, this message translates to:
  /// **'Merhaba, {name}'**
  String homeWelcome(String name);

  /// No description provided for @roleStudent.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenci'**
  String get roleStudent;

  /// No description provided for @roleTeacher.
  ///
  /// In tr, this message translates to:
  /// **'Öğretmen'**
  String get roleTeacher;

  /// No description provided for @roleSuperAdmin.
  ///
  /// In tr, this message translates to:
  /// **'Sistem yöneticisi'**
  String get roleSuperAdmin;

  /// No description provided for @profileLabel.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get profileLabel;

  /// No description provided for @logoutAction.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yap'**
  String get logoutAction;

  /// No description provided for @logoutConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yapsan da hesabın bu cihaza bağlı kalır.'**
  String get logoutConfirmBody;

  /// No description provided for @cancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get cancel;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In tr, this message translates to:
  /// **'E-posta/öğrenci no veya şifre hatalı.'**
  String get errorInvalidCredentials;

  /// No description provided for @errorDeviceTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bu cihaz başka bir öğrenci hesabına bağlı. Her cihazda yalnızca bir öğrenci hesabı kullanılabilir.'**
  String get errorDeviceTaken;

  /// No description provided for @errorDeviceMismatch.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın başka bir cihaza bağlı.'**
  String get errorDeviceMismatch;

  /// No description provided for @errorEmailTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bu e-posta ile kayıtlı bir hesap var.'**
  String get errorEmailTaken;

  /// No description provided for @errorStudentNoTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bu öğrenci numarası ile kayıtlı bir hesap var.'**
  String get errorStudentNoTaken;

  /// No description provided for @errorPlatformNotAllowed.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenciler yalnızca mobil uygulamadan giriş yapabilir.'**
  String get errorPlatformNotAllowed;

  /// No description provided for @errorAccountDisabled.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın devre dışı bırakılmış.'**
  String get errorAccountDisabled;

  /// No description provided for @errorSessionExpired.
  ///
  /// In tr, this message translates to:
  /// **'Oturumun sona erdi, lütfen tekrar giriş yap.'**
  String get errorSessionExpired;

  /// No description provided for @errorValidation.
  ///
  /// In tr, this message translates to:
  /// **'Girilen bilgileri kontrol et.'**
  String get errorValidation;

  /// No description provided for @errorNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.'**
  String get errorNetwork;

  /// No description provided for @errorUnknown.
  ///
  /// In tr, this message translates to:
  /// **'Beklenmeyen bir hata oluştu.'**
  String get errorUnknown;

  /// No description provided for @deviceRequestMessageLabel.
  ///
  /// In tr, this message translates to:
  /// **'Öğretmenine kısa bir açıklama yaz'**
  String get deviceRequestMessageLabel;

  /// No description provided for @deviceRequestMessageHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. Telefonum bozuldu, yenisini aldım.'**
  String get deviceRequestMessageHint;

  /// No description provided for @deviceRequestSend.
  ///
  /// In tr, this message translates to:
  /// **'Talebi gönder'**
  String get deviceRequestSend;

  /// No description provided for @deviceRequestPendingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Talebin onay bekliyor'**
  String get deviceRequestPendingTitle;

  /// No description provided for @deviceRequestPendingBody.
  ///
  /// In tr, this message translates to:
  /// **'Dersinin öğretmeni talebini onayladığında bu cihazdan giriş yapabileceksin. Bu ekran otomatik olarak güncellenir.'**
  String get deviceRequestPendingBody;

  /// No description provided for @deviceRequestApprovedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Talebin onaylandı'**
  String get deviceRequestApprovedTitle;

  /// No description provided for @deviceRequestApprovedBody.
  ///
  /// In tr, this message translates to:
  /// **'Artık bu cihazdan giriş yapabilirsin. Eski cihazındaki oturum kapatıldı.'**
  String get deviceRequestApprovedBody;

  /// No description provided for @deviceRequestRejectedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Talebin reddedildi'**
  String get deviceRequestRejectedTitle;

  /// No description provided for @deviceRequestRejectedBody.
  ///
  /// In tr, this message translates to:
  /// **'Öğretmenin talebini onaylamadı. Açıklamanı güncelleyip yeniden gönderebilirsin.'**
  String get deviceRequestRejectedBody;

  /// No description provided for @deviceRequestSendAgain.
  ///
  /// In tr, this message translates to:
  /// **'Yeni talep gönder'**
  String get deviceRequestSendAgain;

  /// No description provided for @deviceRequestEditMessage.
  ///
  /// In tr, this message translates to:
  /// **'Mesajı düzenle'**
  String get deviceRequestEditMessage;

  /// No description provided for @deviceRequestYourMessage.
  ///
  /// In tr, this message translates to:
  /// **'Mesajın'**
  String get deviceRequestYourMessage;

  /// No description provided for @deviceRequestSentAt.
  ///
  /// In tr, this message translates to:
  /// **'Gönderildi: {date}'**
  String deviceRequestSentAt(String date);

  /// No description provided for @deviceRequestExpired.
  ///
  /// In tr, this message translates to:
  /// **'Talep oturumunun süresi doldu. Durumu görmek için tekrar giriş yap.'**
  String get deviceRequestExpired;

  /// No description provided for @deviceRequestPendingBanner.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen bir cihaz değişikliği talebin var.'**
  String get deviceRequestPendingBanner;

  /// No description provided for @deviceRequestViewStatus.
  ///
  /// In tr, this message translates to:
  /// **'Durumu gör'**
  String get deviceRequestViewStatus;

  /// No description provided for @refresh.
  ///
  /// In tr, this message translates to:
  /// **'Yenile'**
  String get refresh;

  /// No description provided for @retry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar dene'**
  String get retry;

  /// No description provided for @deviceRequestsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Cihaz talepleri'**
  String get deviceRequestsTitle;

  /// No description provided for @deviceRequestsPending.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen'**
  String get deviceRequestsPending;

  /// No description provided for @deviceRequestsAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get deviceRequestsAll;

  /// No description provided for @deviceRequestsEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen cihaz talebi yok.'**
  String get deviceRequestsEmpty;

  /// No description provided for @deviceRequestsEmptyAll.
  ///
  /// In tr, this message translates to:
  /// **'Henüz cihaz talebi yok.'**
  String get deviceRequestsEmptyAll;

  /// No description provided for @oldDevice.
  ///
  /// In tr, this message translates to:
  /// **'Eski cihaz'**
  String get oldDevice;

  /// No description provided for @newDevice.
  ///
  /// In tr, this message translates to:
  /// **'Yeni cihaz'**
  String get newDevice;

  /// No description provided for @noDevice.
  ///
  /// In tr, this message translates to:
  /// **'Bağlı cihaz yok'**
  String get noDevice;

  /// No description provided for @approve.
  ///
  /// In tr, this message translates to:
  /// **'Onayla'**
  String get approve;

  /// No description provided for @reject.
  ///
  /// In tr, this message translates to:
  /// **'Reddet'**
  String get reject;

  /// No description provided for @approveConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'Cihaz değişikliği onaylansın mı?'**
  String get approveConfirmTitle;

  /// No description provided for @approveConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'{name} adlı öğrencinin eski cihazındaki oturumu kapatılacak ve hesabı yeni cihaza bağlanacak.'**
  String approveConfirmBody(String name);

  /// No description provided for @rejectConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'Talep reddedilsin mi?'**
  String get rejectConfirmTitle;

  /// No description provided for @requestApproved.
  ///
  /// In tr, this message translates to:
  /// **'Talep onaylandı'**
  String get requestApproved;

  /// No description provided for @requestRejected.
  ///
  /// In tr, this message translates to:
  /// **'Talep reddedildi'**
  String get requestRejected;

  /// No description provided for @statusPending.
  ///
  /// In tr, this message translates to:
  /// **'Bekliyor'**
  String get statusPending;

  /// No description provided for @statusApproved.
  ///
  /// In tr, this message translates to:
  /// **'Onaylandı'**
  String get statusApproved;

  /// No description provided for @statusRejected.
  ///
  /// In tr, this message translates to:
  /// **'Reddedildi'**
  String get statusRejected;

  /// No description provided for @decidedBy.
  ///
  /// In tr, this message translates to:
  /// **'{name} · {date}'**
  String decidedBy(String name, String date);

  /// No description provided for @errorDeviceRequestPending.
  ///
  /// In tr, this message translates to:
  /// **'Bu cihaz için gönderdiğin talep onay bekliyor.'**
  String get errorDeviceRequestPending;

  /// No description provided for @errorRequestAlreadyDecided.
  ///
  /// In tr, this message translates to:
  /// **'Bu talep zaten karara bağlanmış.'**
  String get errorRequestAlreadyDecided;

  /// No description provided for @errorNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Kayıt bulunamadı.'**
  String get errorNotFound;

  /// No description provided for @errorForbidden.
  ///
  /// In tr, this message translates to:
  /// **'Bu işlem için yetkin yok.'**
  String get errorForbidden;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
