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
  /// **'Attendance Control'**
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

  /// No description provided for @termNone.
  ///
  /// In tr, this message translates to:
  /// **'Aktif dönem yok'**
  String get termNone;

  /// No description provided for @termNoneHint.
  ///
  /// In tr, this message translates to:
  /// **'Ders açılabilmesi için sistem yöneticisinin bir dönemi aktif yapması gerekiyor.'**
  String get termNoneHint;

  /// No description provided for @takeAttendance.
  ///
  /// In tr, this message translates to:
  /// **'Yoklama Al'**
  String get takeAttendance;

  /// No description provided for @joinAttendance.
  ///
  /// In tr, this message translates to:
  /// **'Yoklamaya Katıl'**
  String get joinAttendance;

  /// No description provided for @noOpenSession.
  ///
  /// In tr, this message translates to:
  /// **'Şu an açık yoklama yok'**
  String get noOpenSession;

  /// No description provided for @myCourses.
  ///
  /// In tr, this message translates to:
  /// **'Derslerim'**
  String get myCourses;

  /// No description provided for @addCourse.
  ///
  /// In tr, this message translates to:
  /// **'Ders Ekle'**
  String get addCourse;

  /// No description provided for @newCourse.
  ///
  /// In tr, this message translates to:
  /// **'Yeni ders'**
  String get newCourse;

  /// No description provided for @editCourse.
  ///
  /// In tr, this message translates to:
  /// **'Dersi düzenle'**
  String get editCourse;

  /// No description provided for @addSection.
  ///
  /// In tr, this message translates to:
  /// **'Şube ekle'**
  String get addSection;

  /// No description provided for @editSection.
  ///
  /// In tr, this message translates to:
  /// **'Şubeyi düzenle'**
  String get editSection;

  /// No description provided for @courseNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Ders adı'**
  String get courseNameLabel;

  /// No description provided for @courseCodeLabel.
  ///
  /// In tr, this message translates to:
  /// **'Ders kodu'**
  String get courseCodeLabel;

  /// No description provided for @courseCodeHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. MAT101'**
  String get courseCodeHint;

  /// No description provided for @sectionLabel.
  ///
  /// In tr, this message translates to:
  /// **'Şube'**
  String get sectionLabel;

  /// No description provided for @sectionHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. 1 — şubesizse boş bırak'**
  String get sectionHint;

  /// No description provided for @classroomLabel.
  ///
  /// In tr, this message translates to:
  /// **'Derslik'**
  String get classroomLabel;

  /// No description provided for @classroomHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. B-204'**
  String get classroomHint;

  /// No description provided for @slotsLabel.
  ///
  /// In tr, this message translates to:
  /// **'Gün ve saatler'**
  String get slotsLabel;

  /// No description provided for @addSlot.
  ///
  /// In tr, this message translates to:
  /// **'Gün/saat ekle'**
  String get addSlot;

  /// No description provided for @removeSlot.
  ///
  /// In tr, this message translates to:
  /// **'Bu satırı kaldır'**
  String get removeSlot;

  /// No description provided for @dayLabel.
  ///
  /// In tr, this message translates to:
  /// **'Gün'**
  String get dayLabel;

  /// No description provided for @startLabel.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıç'**
  String get startLabel;

  /// No description provided for @endLabel.
  ///
  /// In tr, this message translates to:
  /// **'Bitiş'**
  String get endLabel;

  /// No description provided for @save.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In tr, this message translates to:
  /// **'Düzenle'**
  String get edit;

  /// No description provided for @validationCourseCode.
  ///
  /// In tr, this message translates to:
  /// **'Harf, rakam veya tire; 2-16 karakter'**
  String get validationCourseCode;

  /// No description provided for @validationTimeOrder.
  ///
  /// In tr, this message translates to:
  /// **'Bitiş saati başlangıçtan sonra olmalı'**
  String get validationTimeOrder;

  /// No description provided for @conflictTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu saatlerde başka dersin var:'**
  String get conflictTitle;

  /// No description provided for @conflictSelf.
  ///
  /// In tr, this message translates to:
  /// **'Formdaki saatler birbiriyle çakışıyor'**
  String get conflictSelf;

  /// No description provided for @noSection.
  ///
  /// In tr, this message translates to:
  /// **'Şubesiz'**
  String get noSection;

  /// No description provided for @sectionName.
  ///
  /// In tr, this message translates to:
  /// **'Şube {name}'**
  String sectionName(String name);

  /// No description provided for @studentCount.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{Öğrenci yok} other{{count} öğrenci}}'**
  String studentCount(int count);

  /// No description provided for @noCoursesTeacher.
  ///
  /// In tr, this message translates to:
  /// **'Henüz dersin yok. İlk dersini ekleyerek başla.'**
  String get noCoursesTeacher;

  /// No description provided for @noCoursesStudent.
  ///
  /// In tr, this message translates to:
  /// **'Henüz hiçbir derse kayıtlı değilsin. Ders kodunu aratarak katılabilirsin.'**
  String get noCoursesStudent;

  /// No description provided for @scheduleEmptyDay.
  ///
  /// In tr, this message translates to:
  /// **'Bu gün dersin yok'**
  String get scheduleEmptyDay;

  /// No description provided for @deleteCourse.
  ///
  /// In tr, this message translates to:
  /// **'Dersi sil'**
  String get deleteCourse;

  /// No description provided for @deleteSection.
  ///
  /// In tr, this message translates to:
  /// **'Şubeyi sil'**
  String get deleteSection;

  /// No description provided for @deleteCourseConfirm.
  ///
  /// In tr, this message translates to:
  /// **'{code} dersi ve tüm şubeleri silinsin mi? Öğrencisi olmuş şubeler silinmez, arşivlenir.'**
  String deleteCourseConfirm(String code);

  /// No description provided for @deleteSectionConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Bu şube silinsin mi? Öğrencisi olduysa silinmez, arşivlenir ve öğrenciler dersten çıkarılır.'**
  String get deleteSectionConfirm;

  /// No description provided for @resultDeleted.
  ///
  /// In tr, this message translates to:
  /// **'Silindi'**
  String get resultDeleted;

  /// No description provided for @resultArchived.
  ///
  /// In tr, this message translates to:
  /// **'Geçmiş kaydı olduğu için arşivlendi'**
  String get resultArchived;

  /// No description provided for @students.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenciler'**
  String get students;

  /// No description provided for @noStudents.
  ///
  /// In tr, this message translates to:
  /// **'Bu şubede henüz öğrenci yok.'**
  String get noStudents;

  /// No description provided for @searchCourseHint.
  ///
  /// In tr, this message translates to:
  /// **'Ders kodu (örn. MAT101)'**
  String get searchCourseHint;

  /// No description provided for @searchNoResults.
  ///
  /// In tr, this message translates to:
  /// **'Bu kodla açılmış ders bulunamadı.'**
  String get searchNoResults;

  /// No description provided for @searchMinChars.
  ///
  /// In tr, this message translates to:
  /// **'Aramak için ders kodunun en az 2 karakterini yaz.'**
  String get searchMinChars;

  /// No description provided for @join.
  ///
  /// In tr, this message translates to:
  /// **'Katıl'**
  String get join;

  /// No description provided for @joined.
  ///
  /// In tr, this message translates to:
  /// **'Kayıtlısın'**
  String get joined;

  /// No description provided for @joinConfirm.
  ///
  /// In tr, this message translates to:
  /// **'{course} dersine katılmak istiyor musun?'**
  String joinConfirm(String course);

  /// No description provided for @joinedSnack.
  ///
  /// In tr, this message translates to:
  /// **'Derse katıldın'**
  String get joinedSnack;

  /// No description provided for @leaveCourse.
  ///
  /// In tr, this message translates to:
  /// **'Dersten ayrıl'**
  String get leaveCourse;

  /// No description provided for @leaveConfirm.
  ///
  /// In tr, this message translates to:
  /// **'{code} dersinden ayrılmak istiyor musun? Yoklama geçmişin korunur.'**
  String leaveConfirm(String code);

  /// No description provided for @leftSnack.
  ///
  /// In tr, this message translates to:
  /// **'Dersten ayrıldın'**
  String get leftSnack;

  /// No description provided for @otherSectionEnrolled.
  ///
  /// In tr, this message translates to:
  /// **'Bu derste başka bir şubeye kayıtlısın. Şube değiştirmek için önce Derslerim\'den ayrıl.'**
  String get otherSectionEnrolled;

  /// No description provided for @saved.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedildi'**
  String get saved;

  /// No description provided for @termsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Dönemler'**
  String get termsTitle;

  /// No description provided for @teachersTitle.
  ///
  /// In tr, this message translates to:
  /// **'Öğretmenler'**
  String get teachersTitle;

  /// No description provided for @newTerm.
  ///
  /// In tr, this message translates to:
  /// **'Yeni dönem'**
  String get newTerm;

  /// No description provided for @editTerm.
  ///
  /// In tr, this message translates to:
  /// **'Dönemi düzenle'**
  String get editTerm;

  /// No description provided for @termNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Dönem adı'**
  String get termNameLabel;

  /// No description provided for @termNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. 2026-2027 Güz'**
  String get termNameHint;

  /// No description provided for @startDateLabel.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıç tarihi'**
  String get startDateLabel;

  /// No description provided for @endDateLabel.
  ///
  /// In tr, this message translates to:
  /// **'Bitiş tarihi'**
  String get endDateLabel;

  /// No description provided for @makeActive.
  ///
  /// In tr, this message translates to:
  /// **'Aktif dönem yap'**
  String get makeActive;

  /// No description provided for @activeBadge.
  ///
  /// In tr, this message translates to:
  /// **'Aktif'**
  String get activeBadge;

  /// No description provided for @noTerms.
  ///
  /// In tr, this message translates to:
  /// **'Henüz dönem yok. Ders açılabilmesi için bir dönem oluşturup aktif yap.'**
  String get noTerms;

  /// No description provided for @newTeacher.
  ///
  /// In tr, this message translates to:
  /// **'Yeni öğretmen'**
  String get newTeacher;

  /// No description provided for @noTeachers.
  ///
  /// In tr, this message translates to:
  /// **'Henüz öğretmen hesabı yok.'**
  String get noTeachers;

  /// No description provided for @teacherCreated.
  ///
  /// In tr, this message translates to:
  /// **'Öğretmen hesabı oluşturuldu'**
  String get teacherCreated;

  /// No description provided for @teacherEmailLabel.
  ///
  /// In tr, this message translates to:
  /// **'E-posta'**
  String get teacherEmailLabel;

  /// No description provided for @initialPasswordLabel.
  ///
  /// In tr, this message translates to:
  /// **'Geçici şifre'**
  String get initialPasswordLabel;

  /// No description provided for @validationDateOrder.
  ///
  /// In tr, this message translates to:
  /// **'Bitiş tarihi başlangıçtan sonra olmalı'**
  String get validationDateOrder;

  /// No description provided for @errorNoActiveTerm.
  ///
  /// In tr, this message translates to:
  /// **'Aktif dönem yok. Sistem yöneticisinin bir dönemi aktif yapması gerekiyor.'**
  String get errorNoActiveTerm;

  /// No description provided for @errorScheduleConflict.
  ///
  /// In tr, this message translates to:
  /// **'Bu saatlerde başka bir dersin var.'**
  String get errorScheduleConflict;

  /// No description provided for @errorSectionNameTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bu derste aynı adlı bir şube zaten var.'**
  String get errorSectionNameTaken;

  /// No description provided for @errorCourseCodeTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bu kodla bir dersin zaten var.'**
  String get errorCourseCodeTaken;

  /// No description provided for @errorAlreadyEnrolled.
  ///
  /// In tr, this message translates to:
  /// **'Bu derste zaten bir şubeye kayıtlısın.'**
  String get errorAlreadyEnrolled;

  /// No description provided for @errorTermClosed.
  ///
  /// In tr, this message translates to:
  /// **'Geçmiş dönemin derslerinde değişiklik yapılamaz.'**
  String get errorTermClosed;

  /// No description provided for @errorTermNameTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bu adla bir dönem zaten var.'**
  String get errorTermNameTaken;

  /// No description provided for @errorSectionArchived.
  ///
  /// In tr, this message translates to:
  /// **'Arşivlenmiş şube düzenlenemez.'**
  String get errorSectionArchived;

  /// No description provided for @startAttendanceTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yoklama başlat'**
  String get startAttendanceTitle;

  /// No description provided for @openSessionExists.
  ///
  /// In tr, this message translates to:
  /// **'Açık yoklaman var'**
  String get openSessionExists;

  /// No description provided for @backToQr.
  ///
  /// In tr, this message translates to:
  /// **'QR ekranına dön'**
  String get backToQr;

  /// No description provided for @detectedCourse.
  ///
  /// In tr, this message translates to:
  /// **'Şu anki dersin'**
  String get detectedCourse;

  /// No description provided for @noMatchHint.
  ///
  /// In tr, this message translates to:
  /// **'Şu an programında ders görünmüyor. Yoklama alacağın şubeyi seç.'**
  String get noMatchHint;

  /// No description provided for @multipleMatchHint.
  ///
  /// In tr, this message translates to:
  /// **'Birden fazla ders eşleşti. Yoklama alacağın şubeyi seç.'**
  String get multipleMatchHint;

  /// No description provided for @change.
  ///
  /// In tr, this message translates to:
  /// **'Değiştir'**
  String get change;

  /// No description provided for @chooseSection.
  ///
  /// In tr, this message translates to:
  /// **'Şube seç'**
  String get chooseSection;

  /// No description provided for @durationQuestion.
  ///
  /// In tr, this message translates to:
  /// **'Yoklama kaç dakika açık kalsın?'**
  String get durationQuestion;

  /// No description provided for @minutesShort.
  ///
  /// In tr, this message translates to:
  /// **'{n} dk'**
  String minutesShort(int n);

  /// No description provided for @custom.
  ///
  /// In tr, this message translates to:
  /// **'Özel'**
  String get custom;

  /// No description provided for @customDurationTitle.
  ///
  /// In tr, this message translates to:
  /// **'Süre (dakika)'**
  String get customDurationTitle;

  /// No description provided for @validationDuration.
  ///
  /// In tr, this message translates to:
  /// **'1 ile 180 arasında bir sayı gir'**
  String get validationDuration;

  /// No description provided for @start.
  ///
  /// In tr, this message translates to:
  /// **'Başlat'**
  String get start;

  /// No description provided for @presentOf.
  ///
  /// In tr, this message translates to:
  /// **'{present} / {total} katıldı'**
  String presentOf(int present, int total);

  /// No description provided for @remaining.
  ///
  /// In tr, this message translates to:
  /// **'{time} kaldı'**
  String remaining(String time);

  /// No description provided for @finish.
  ///
  /// In tr, this message translates to:
  /// **'Bitir'**
  String get finish;

  /// No description provided for @finishConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yoklama bitirilsin mi?'**
  String get finishConfirmTitle;

  /// No description provided for @finishConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'Katılmayan öğrenciler \"Gelmedi\" olarak kaydedilecek.'**
  String get finishConfirmBody;

  /// No description provided for @projection.
  ///
  /// In tr, this message translates to:
  /// **'Tam ekran'**
  String get projection;

  /// No description provided for @exitProjection.
  ///
  /// In tr, this message translates to:
  /// **'Tam ekrandan çık'**
  String get exitProjection;

  /// No description provided for @participantsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Katılanlar'**
  String get participantsTitle;

  /// No description provided for @noParticipantsYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz katılan yok'**
  String get noParticipantsYet;

  /// No description provided for @liveDisconnected.
  ///
  /// In tr, this message translates to:
  /// **'Canlı bağlantı koptu, yeniden bağlanılıyor…'**
  String get liveDisconnected;

  /// No description provided for @sessionClosedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yoklama kapandı'**
  String get sessionClosedTitle;

  /// No description provided for @sessionClosedSummary.
  ///
  /// In tr, this message translates to:
  /// **'{present} öğrenci katıldı, {absent} öğrenci gelmedi.'**
  String sessionClosedSummary(int present, int absent);

  /// No description provided for @backToHome.
  ///
  /// In tr, this message translates to:
  /// **'Ana sayfaya dön'**
  String get backToHome;

  /// No description provided for @activeSessionCaption.
  ///
  /// In tr, this message translates to:
  /// **'{course} yoklaması açık'**
  String activeSessionCaption(String course);

  /// No description provided for @alreadyJoinedCaption.
  ///
  /// In tr, this message translates to:
  /// **'Bu yoklamaya katıldın ✓'**
  String get alreadyJoinedCaption;

  /// No description provided for @scanTitle.
  ///
  /// In tr, this message translates to:
  /// **'QR okut'**
  String get scanTitle;

  /// No description provided for @scanHint.
  ///
  /// In tr, this message translates to:
  /// **'Tahtadaki QR kodu çerçevenin içine getir'**
  String get scanHint;

  /// No description provided for @torch.
  ///
  /// In tr, this message translates to:
  /// **'Flaş'**
  String get torch;

  /// No description provided for @cameraDenied.
  ///
  /// In tr, this message translates to:
  /// **'Kamera izni verilmedi. QR okutmak için ayarlardan kamera iznini aç.'**
  String get cameraDenied;

  /// No description provided for @openSettings.
  ///
  /// In tr, this message translates to:
  /// **'Ayarları aç'**
  String get openSettings;

  /// No description provided for @cameraError.
  ///
  /// In tr, this message translates to:
  /// **'Kamera açılamadı.'**
  String get cameraError;

  /// No description provided for @scanSuccess.
  ///
  /// In tr, this message translates to:
  /// **'{course} yoklamasına katıldın'**
  String scanSuccess(String course);

  /// No description provided for @scanAgain.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar okut'**
  String get scanAgain;

  /// No description provided for @errorQrExpired.
  ///
  /// In tr, this message translates to:
  /// **'QR kodunun süresi doldu, tekrar okut.'**
  String get errorQrExpired;

  /// No description provided for @errorQrInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Bu bir yoklama QR kodu değil.'**
  String get errorQrInvalid;

  /// No description provided for @errorSessionClosed.
  ///
  /// In tr, this message translates to:
  /// **'Bu yoklama kapandı.'**
  String get errorSessionClosed;

  /// No description provided for @errorNotEnrolled.
  ///
  /// In tr, this message translates to:
  /// **'Bu derse kayıtlı değilsin.'**
  String get errorNotEnrolled;

  /// No description provided for @errorAlreadyMarked.
  ///
  /// In tr, this message translates to:
  /// **'Bu yoklamaya zaten katıldın.'**
  String get errorAlreadyMarked;

  /// No description provided for @errorSessionAlreadyOpen.
  ///
  /// In tr, this message translates to:
  /// **'Bu şube için zaten açık bir yoklama var.'**
  String get errorSessionAlreadyOpen;

  /// No description provided for @errorRateLimited.
  ///
  /// In tr, this message translates to:
  /// **'Çok fazla deneme yaptın. Biraz bekleyip tekrar dene.'**
  String get errorRateLimited;

  /// No description provided for @errorScanDevice.
  ///
  /// In tr, this message translates to:
  /// **'Yetkisiz cihaz: hesabın başka bir cihaza bağlı.'**
  String get errorScanDevice;

  /// No description provided for @absenceUsage.
  ///
  /// In tr, this message translates to:
  /// **'{absent} / {limit} devamsızlık'**
  String absenceUsage(int absent, int limit);

  /// No description provided for @remainingRights.
  ///
  /// In tr, this message translates to:
  /// **'{n, plural, =0{Devamsızlık hakkın kalmadı} other{{n} hak kaldı}}'**
  String remainingRights(int n);

  /// No description provided for @overLimit.
  ///
  /// In tr, this message translates to:
  /// **'Sınır aşıldı ({n} fazla)'**
  String overLimit(int n);

  /// No description provided for @statTotal.
  ///
  /// In tr, this message translates to:
  /// **'Oturum'**
  String get statTotal;

  /// No description provided for @statPresent.
  ///
  /// In tr, this message translates to:
  /// **'Geldi'**
  String get statPresent;

  /// No description provided for @statAbsent.
  ///
  /// In tr, this message translates to:
  /// **'Gelmedi'**
  String get statAbsent;

  /// No description provided for @statRemaining.
  ///
  /// In tr, this message translates to:
  /// **'Kalan hak'**
  String get statRemaining;

  /// No description provided for @notYet.
  ///
  /// In tr, this message translates to:
  /// **'Okutmadı'**
  String get notYet;

  /// No description provided for @sessionHistory.
  ///
  /// In tr, this message translates to:
  /// **'Oturum geçmişi'**
  String get sessionHistory;

  /// No description provided for @noSessionsYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz yoklama yapılmadı.'**
  String get noSessionsYet;

  /// No description provided for @editedBy.
  ///
  /// In tr, this message translates to:
  /// **'{name} değiştirdi'**
  String editedBy(String name);

  /// No description provided for @manualBadge.
  ///
  /// In tr, this message translates to:
  /// **'elle düzeltildi'**
  String get manualBadge;

  /// No description provided for @tabSessions.
  ///
  /// In tr, this message translates to:
  /// **'Oturumlar'**
  String get tabSessions;

  /// No description provided for @participationRate.
  ///
  /// In tr, this message translates to:
  /// **'Katılım oranı'**
  String get participationRate;

  /// No description provided for @sessionOpenBadge.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get sessionOpenBadge;

  /// No description provided for @tapToToggle.
  ///
  /// In tr, this message translates to:
  /// **'Durumu değiştirmek için öğrenciye dokun.'**
  String get tapToToggle;

  /// No description provided for @markedPresent.
  ///
  /// In tr, this message translates to:
  /// **'{name}: Geldi olarak değiştirildi'**
  String markedPresent(String name);

  /// No description provided for @markedAbsent.
  ///
  /// In tr, this message translates to:
  /// **'{name}: Gelmedi olarak değiştirildi'**
  String markedAbsent(String name);

  /// No description provided for @undo.
  ///
  /// In tr, this message translates to:
  /// **'Geri al'**
  String get undo;

  /// No description provided for @absenceLimitField.
  ///
  /// In tr, this message translates to:
  /// **'Devamsızlık hakkı (opsiyonel)'**
  String get absenceLimitField;

  /// No description provided for @absenceLimitHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. 4 — boş bırakırsan sınır olmaz'**
  String get absenceLimitHint;

  /// No description provided for @absenceLimitHelper.
  ///
  /// In tr, this message translates to:
  /// **'Açtığın her yoklama 1 oturum sayılır; gelmeyenin hakkı 1 düşer.'**
  String get absenceLimitHelper;

  /// No description provided for @validationAbsenceLimit.
  ///
  /// In tr, this message translates to:
  /// **'0 ile 500 arasında bir sayı gir'**
  String get validationAbsenceLimit;

  /// No description provided for @absenceLimitInfo.
  ///
  /// In tr, this message translates to:
  /// **'Devamsızlık hakkı: {n}'**
  String absenceLimitInfo(int n);

  /// No description provided for @noAbsenceLimit.
  ///
  /// In tr, this message translates to:
  /// **'Devamsızlık sınırı yok'**
  String get noAbsenceLimit;

  /// No description provided for @absenceCountOnly.
  ///
  /// In tr, this message translates to:
  /// **'{absent} devamsızlık · {held} oturum'**
  String absenceCountOnly(int absent, int held);

  /// No description provided for @studentLimitInfo.
  ///
  /// In tr, this message translates to:
  /// **'Bu derste {n} devamsızlık hakkın var. Açılan her yoklamaya katılmazsan 1 hak düşer.'**
  String studentLimitInfo(int n);

  /// No description provided for @studentNoLimitInfo.
  ///
  /// In tr, this message translates to:
  /// **'Bu derste devamsızlık sınırı yok; katılmadığın yoklamalar yine kaydedilir.'**
  String get studentNoLimitInfo;

  /// No description provided for @navHome.
  ///
  /// In tr, this message translates to:
  /// **'Ana sayfa'**
  String get navHome;

  /// No description provided for @navSchedule.
  ///
  /// In tr, this message translates to:
  /// **'Ders programım'**
  String get navSchedule;

  /// No description provided for @navProfile.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get navProfile;

  /// No description provided for @today.
  ///
  /// In tr, this message translates to:
  /// **'Bugün'**
  String get today;

  /// No description provided for @accountSection.
  ///
  /// In tr, this message translates to:
  /// **'Hesap'**
  String get accountSection;

  /// No description provided for @appearanceSection.
  ///
  /// In tr, this message translates to:
  /// **'Görünüm'**
  String get appearanceSection;

  /// No description provided for @changeEmail.
  ///
  /// In tr, this message translates to:
  /// **'E-postayı değiştir'**
  String get changeEmail;

  /// No description provided for @changePassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi değiştir'**
  String get changePassword;

  /// No description provided for @currentPasswordLabel.
  ///
  /// In tr, this message translates to:
  /// **'Mevcut şifre'**
  String get currentPasswordLabel;

  /// No description provided for @newPasswordLabel.
  ///
  /// In tr, this message translates to:
  /// **'Yeni şifre'**
  String get newPasswordLabel;

  /// No description provided for @newEmailLabel.
  ///
  /// In tr, this message translates to:
  /// **'Yeni e-posta'**
  String get newEmailLabel;

  /// No description provided for @emailChanged.
  ///
  /// In tr, this message translates to:
  /// **'E-posta adresin güncellendi'**
  String get emailChanged;

  /// No description provided for @passwordChanged.
  ///
  /// In tr, this message translates to:
  /// **'Şifren güncellendi. Diğer cihazlardaki oturumlar kapatıldı.'**
  String get passwordChanged;

  /// No description provided for @deviceTransferTitle.
  ///
  /// In tr, this message translates to:
  /// **'Cihaz değişikliği talebi'**
  String get deviceTransferTitle;

  /// No description provided for @deviceTransferInfo.
  ///
  /// In tr, this message translates to:
  /// **'Yeni bir telefona geçeceksen sebebini yaz. Sistem yöneticisi onaylarsa önce bu cihazdan çıkış yapar, sonra yeni cihazında bir kez giriş yapabilirsin. Hesabın aynı anda yalnızca tek cihazda açık olabilir.'**
  String get deviceTransferInfo;

  /// No description provided for @deviceTransferReasonLabel.
  ///
  /// In tr, this message translates to:
  /// **'Sebep'**
  String get deviceTransferReasonLabel;

  /// No description provided for @deviceTransferReasonHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. Yeni telefon aldım, eskisini kullanmayacağım.'**
  String get deviceTransferReasonHint;

  /// No description provided for @deviceTransferSend.
  ///
  /// In tr, this message translates to:
  /// **'Talebi gönder'**
  String get deviceTransferSend;

  /// No description provided for @deviceTransferUpdate.
  ///
  /// In tr, this message translates to:
  /// **'Sebebi güncelle'**
  String get deviceTransferUpdate;

  /// No description provided for @deviceTransferSent.
  ///
  /// In tr, this message translates to:
  /// **'Talebin sistem yöneticisine iletildi'**
  String get deviceTransferSent;

  /// No description provided for @transferPending.
  ///
  /// In tr, this message translates to:
  /// **'Talebin onay bekliyor'**
  String get transferPending;

  /// No description provided for @transferPendingBody.
  ///
  /// In tr, this message translates to:
  /// **'Sistem yöneticisi onaylayınca burada göreceksin. İstersen sebebini güncelleyebilirsin.'**
  String get transferPendingBody;

  /// No description provided for @transferApproved.
  ///
  /// In tr, this message translates to:
  /// **'Talebin onaylandı'**
  String get transferApproved;

  /// No description provided for @transferApprovedBody.
  ///
  /// In tr, this message translates to:
  /// **'Önce bu cihazdan çıkış yap, sonra yeni cihazında giriş yap. İzin yalnızca bir kez kullanılabilir.'**
  String get transferApprovedBody;

  /// No description provided for @logoutNow.
  ///
  /// In tr, this message translates to:
  /// **'Bu cihazdan çıkış yap'**
  String get logoutNow;

  /// No description provided for @transferUsed.
  ///
  /// In tr, this message translates to:
  /// **'Cihaz değişikliği tamamlandı'**
  String get transferUsed;

  /// No description provided for @transferUsedBody.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın {device} cihazına geçirildi.'**
  String transferUsedBody(String device);

  /// No description provided for @transferRejected.
  ///
  /// In tr, this message translates to:
  /// **'Talebin reddedildi'**
  String get transferRejected;

  /// No description provided for @transferRejectedBody.
  ///
  /// In tr, this message translates to:
  /// **'Yeni bir sebep yazarak tekrar talep gönderebilirsin.'**
  String get transferRejectedBody;

  /// No description provided for @requestsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Talepler'**
  String get requestsTitle;

  /// No description provided for @kindTransfer.
  ///
  /// In tr, this message translates to:
  /// **'Cihaz değiştirme izni'**
  String get kindTransfer;

  /// No description provided for @kindNewDevice.
  ///
  /// In tr, this message translates to:
  /// **'Yeni cihazdan giriş'**
  String get kindNewDevice;

  /// No description provided for @newDeviceNotYet.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenci izni kullanınca belli olacak'**
  String get newDeviceNotYet;

  /// No description provided for @approveTransferBody.
  ///
  /// In tr, this message translates to:
  /// **'{name} adlı öğrenciye tek seferlik başka cihazdan giriş izni verilecek. Öğrenci mevcut cihazından çıkış yapınca yeni cihazında giriş yapabilir.'**
  String approveTransferBody(String name);

  /// No description provided for @transferUsedAt.
  ///
  /// In tr, this message translates to:
  /// **'İzin kullanıldı'**
  String get transferUsedAt;

  /// No description provided for @errorLogoutRequired.
  ///
  /// In tr, this message translates to:
  /// **'Yeni cihazdan girebilmek için önce eski cihazından çıkış yapmalısın.'**
  String get errorLogoutRequired;

  /// No description provided for @errorWrongPassword.
  ///
  /// In tr, this message translates to:
  /// **'Mevcut şifre hatalı.'**
  String get errorWrongPassword;

  /// No description provided for @errorTransferAlreadyApproved.
  ///
  /// In tr, this message translates to:
  /// **'Onaylanmış ve henüz kullanmadığın bir iznin var.'**
  String get errorTransferAlreadyApproved;

  /// No description provided for @superAdminDecides.
  ///
  /// In tr, this message translates to:
  /// **'Bu talebi sistem yöneticisi onaylar; sen yalnızca görüntüleyebilirsin.'**
  String get superAdminDecides;

  /// No description provided for @errorSuperAdminOnly.
  ///
  /// In tr, this message translates to:
  /// **'Bu talebi yalnızca sistem yöneticisi onaylayabilir.'**
  String get errorSuperAdminOnly;

  /// No description provided for @exportTitle.
  ///
  /// In tr, this message translates to:
  /// **'Dışa aktar'**
  String get exportTitle;

  /// No description provided for @exportScope.
  ///
  /// In tr, this message translates to:
  /// **'Kapsam'**
  String get exportScope;

  /// No description provided for @allSections.
  ///
  /// In tr, this message translates to:
  /// **'Tüm şubeler'**
  String get allSections;

  /// No description provided for @dateRange.
  ///
  /// In tr, this message translates to:
  /// **'Tarih aralığı'**
  String get dateRange;

  /// No description provided for @wholeTerm.
  ///
  /// In tr, this message translates to:
  /// **'Tüm dönem'**
  String get wholeTerm;

  /// No description provided for @formatLabel.
  ///
  /// In tr, this message translates to:
  /// **'Biçim'**
  String get formatLabel;

  /// No description provided for @formatXlsx.
  ///
  /// In tr, this message translates to:
  /// **'Excel (XLSX)'**
  String get formatXlsx;

  /// No description provided for @formatCsv.
  ///
  /// In tr, this message translates to:
  /// **'CSV'**
  String get formatCsv;

  /// No description provided for @exportAction.
  ///
  /// In tr, this message translates to:
  /// **'Dışa aktar'**
  String get exportAction;

  /// No description provided for @exportReady.
  ///
  /// In tr, this message translates to:
  /// **'Dosya hazır: {name}'**
  String exportReady(String name);

  /// No description provided for @exportInfo.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenciler satırlarda, kapanmış yoklamalar sütunlarda: + geldi, − gelmedi. Excel\'de hücreler yeşil/kırmızı renklendirilir.'**
  String get exportInfo;

  /// No description provided for @errorInvalidDateRange.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıç tarihi bitişten sonra olamaz.'**
  String get errorInvalidDateRange;

  /// No description provided for @usersTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcılar'**
  String get usersTitle;

  /// No description provided for @usersSearchHint.
  ///
  /// In tr, this message translates to:
  /// **'Ad, e-posta veya öğrenci no'**
  String get usersSearchHint;

  /// No description provided for @usersNoResults.
  ///
  /// In tr, this message translates to:
  /// **'Eşleşen kullanıcı yok.'**
  String get usersNoResults;

  /// No description provided for @filterAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get filterAll;

  /// No description provided for @accountDisabledBadge.
  ///
  /// In tr, this message translates to:
  /// **'Devre dışı'**
  String get accountDisabledBadge;

  /// No description provided for @resetPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi sıfırla'**
  String get resetPassword;

  /// No description provided for @resetPasswordConfirm.
  ///
  /// In tr, this message translates to:
  /// **'{name} için geçici şifre oluşturulsun mu?'**
  String resetPasswordConfirm(String name);

  /// No description provided for @resetPasswordBody.
  ///
  /// In tr, this message translates to:
  /// **'Mevcut şifre geçersiz olur ve tüm cihazlardaki oturumlar kapanır. Cihaz bağlantısı değişmez.'**
  String get resetPasswordBody;

  /// No description provided for @tempPasswordTitle.
  ///
  /// In tr, this message translates to:
  /// **'Geçici şifre'**
  String get tempPasswordTitle;

  /// No description provided for @tempPasswordInfo.
  ///
  /// In tr, this message translates to:
  /// **'Bu şifre yalnızca şimdi gösterilir. {name} ile paylaş; giriş yaptıktan sonra Profil\'den kendi şifresini belirlemeli.'**
  String tempPasswordInfo(String name);

  /// No description provided for @copy.
  ///
  /// In tr, this message translates to:
  /// **'Kopyala'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In tr, this message translates to:
  /// **'Kopyalandı'**
  String get copied;

  /// No description provided for @done.
  ///
  /// In tr, this message translates to:
  /// **'Tamam'**
  String get done;

  /// No description provided for @disableAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı devre dışı bırak'**
  String get disableAccount;

  /// No description provided for @enableAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı etkinleştir'**
  String get enableAccount;

  /// No description provided for @disableAccountConfirm.
  ///
  /// In tr, this message translates to:
  /// **'{name} giriş yapamayacak ve açık oturumları kapanacak. Dersleri ve yoklama geçmişi korunur; hesap yeniden etkinleştirilebilir.'**
  String disableAccountConfirm(String name);

  /// No description provided for @accountDisabledDone.
  ///
  /// In tr, this message translates to:
  /// **'Hesap devre dışı bırakıldı'**
  String get accountDisabledDone;

  /// No description provided for @accountEnabledDone.
  ///
  /// In tr, this message translates to:
  /// **'Hesap etkinleştirildi'**
  String get accountEnabledDone;

  /// No description provided for @errorCannotManageSelf.
  ///
  /// In tr, this message translates to:
  /// **'Kendi hesabın için Profil\'i kullan.'**
  String get errorCannotManageSelf;

  /// No description provided for @deleteStudent.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenciyi sil'**
  String get deleteStudent;

  /// No description provided for @deleteStudentConfirm.
  ///
  /// In tr, this message translates to:
  /// **'{name} kalıcı olarak silinsin mi?'**
  String deleteStudentConfirm(String name);

  /// No description provided for @deleteStudentBody.
  ///
  /// In tr, this message translates to:
  /// **'Öğrencinin hesabı, tüm yoklama kayıtları, ders kayıtları, cihazları ve talepleri silinir. Bu işlem geri alınamaz; yalnızca hesabı kapatmak için \"Hesabı devre dışı bırak\"ı kullan.'**
  String get deleteStudentBody;

  /// No description provided for @studentDeleted.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenci silindi'**
  String get studentDeleted;

  /// No description provided for @errorOnlyStudentsDeletable.
  ///
  /// In tr, this message translates to:
  /// **'Öğretmen hesapları silinmez, devre dışı bırakılır.'**
  String get errorOnlyStudentsDeletable;

  /// No description provided for @navOverview.
  ///
  /// In tr, this message translates to:
  /// **'Genel bakış'**
  String get navOverview;

  /// No description provided for @dashboardOpenSessions.
  ///
  /// In tr, this message translates to:
  /// **'Açık yoklamalar'**
  String get dashboardOpenSessions;

  /// No description provided for @dashboardToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü dersler'**
  String get dashboardToday;

  /// No description provided for @dashboardNoClassesToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün programında ders yok.'**
  String get dashboardNoClassesToday;

  /// No description provided for @dashboardNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi'**
  String get dashboardNow;

  /// No description provided for @dashboardNext.
  ///
  /// In tr, this message translates to:
  /// **'Sıradaki'**
  String get dashboardNext;

  /// No description provided for @dashboardDone.
  ///
  /// In tr, this message translates to:
  /// **'Bitti'**
  String get dashboardDone;

  /// No description provided for @dashboardAtRisk.
  ///
  /// In tr, this message translates to:
  /// **'Devamsızlık riski'**
  String get dashboardAtRisk;

  /// No description provided for @dashboardNoAtRisk.
  ///
  /// In tr, this message translates to:
  /// **'Hakkı azalan öğrenci yok.'**
  String get dashboardNoAtRisk;

  /// No description provided for @dashboardRecent.
  ///
  /// In tr, this message translates to:
  /// **'Son yoklamalar'**
  String get dashboardRecent;

  /// No description provided for @dashboardNoRecent.
  ///
  /// In tr, this message translates to:
  /// **'Henüz kapanmış yoklama yok. İlk yoklamayı aldığında katılım burada görünür.'**
  String get dashboardNoRecent;

  /// No description provided for @dashboardParticipation.
  ///
  /// In tr, this message translates to:
  /// **'Katılım oranı'**
  String get dashboardParticipation;

  /// No description provided for @statsActiveTerm.
  ///
  /// In tr, this message translates to:
  /// **'Aktif dönem'**
  String get statsActiveTerm;

  /// No description provided for @statsTeachers.
  ///
  /// In tr, this message translates to:
  /// **'Öğretmen'**
  String get statsTeachers;

  /// No description provided for @statsStudents.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenci'**
  String get statsStudents;

  /// No description provided for @statsCourses.
  ///
  /// In tr, this message translates to:
  /// **'Ders (bu dönem)'**
  String get statsCourses;

  /// No description provided for @statsSessionsToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü yoklama'**
  String get statsSessionsToday;

  /// No description provided for @statsOpenSessions.
  ///
  /// In tr, this message translates to:
  /// **'Açık yoklama'**
  String get statsOpenSessions;

  /// No description provided for @statsPendingRequests.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen talep'**
  String get statsPendingRequests;

  /// No description provided for @statsDisabled.
  ///
  /// In tr, this message translates to:
  /// **'Devre dışı hesap'**
  String get statsDisabled;

  /// No description provided for @systemOverview.
  ///
  /// In tr, this message translates to:
  /// **'Sistem özeti'**
  String get systemOverview;

  /// No description provided for @viewAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get viewAll;

  /// No description provided for @createTerm.
  ///
  /// In tr, this message translates to:
  /// **'Dönem oluştur'**
  String get createTerm;

  /// No description provided for @termNoneHintTeacher.
  ///
  /// In tr, this message translates to:
  /// **'Ders açabilmen için sistem yöneticisinin bir dönemi aktif yapması gerekiyor.'**
  String get termNoneHintTeacher;

  /// No description provided for @studentsSearchHint.
  ///
  /// In tr, this message translates to:
  /// **'Ad veya numara ara'**
  String get studentsSearchHint;

  /// No description provided for @onlyAtRisk.
  ///
  /// In tr, this message translates to:
  /// **'Yalnızca riskli'**
  String get onlyAtRisk;

  /// No description provided for @colStudent.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenci'**
  String get colStudent;

  /// No description provided for @colStudentNo.
  ///
  /// In tr, this message translates to:
  /// **'Numara'**
  String get colStudentNo;

  /// No description provided for @colEmail.
  ///
  /// In tr, this message translates to:
  /// **'E-posta'**
  String get colEmail;

  /// No description provided for @colRole.
  ///
  /// In tr, this message translates to:
  /// **'Rol'**
  String get colRole;

  /// No description provided for @colStatus.
  ///
  /// In tr, this message translates to:
  /// **'Durum'**
  String get colStatus;

  /// No description provided for @attendanceTable.
  ///
  /// In tr, this message translates to:
  /// **'Devam tablosu'**
  String get attendanceTable;

  /// No description provided for @matrixEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Henüz kapanmış yoklama yok. Tablo ilk yoklamadan sonra dolar.'**
  String get matrixEmpty;

  /// No description provided for @matrixHint.
  ///
  /// In tr, this message translates to:
  /// **'Hücreye tıklayarak Geldi ↔ Gelmedi değiştir. Değişiklikler kaydedilir ve geri alınabilir.'**
  String get matrixHint;

  /// No description provided for @matrixNotInSection.
  ///
  /// In tr, this message translates to:
  /// **'Bu oturumda şubede değildi'**
  String get matrixNotInSection;

  /// No description provided for @noStudentsHint.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenciler uygulamada {code} kodunu aratarak bu şubeye katılır.'**
  String noStudentsHint(String code);

  /// No description provided for @noMatchingStudents.
  ///
  /// In tr, this message translates to:
  /// **'Filtreye uyan öğrenci yok.'**
  String get noMatchingStudents;

  /// No description provided for @selectedCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} seçili'**
  String selectedCount(int count);

  /// No description provided for @bulkDisableConfirm.
  ///
  /// In tr, this message translates to:
  /// **'{count} hesap devre dışı bırakılsın mı?'**
  String bulkDisableConfirm(int count);

  /// No description provided for @bulkDone.
  ///
  /// In tr, this message translates to:
  /// **'{count} hesap güncellendi'**
  String bulkDone(int count);

  /// No description provided for @previousPage.
  ///
  /// In tr, this message translates to:
  /// **'Önceki sayfa'**
  String get previousPage;

  /// No description provided for @nextPage.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki sayfa'**
  String get nextPage;

  /// No description provided for @pageLabel.
  ///
  /// In tr, this message translates to:
  /// **'Sayfa {page}'**
  String pageLabel(int page);

  /// No description provided for @extendTime.
  ///
  /// In tr, this message translates to:
  /// **'Süreyi uzat'**
  String get extendTime;

  /// No description provided for @extendBy.
  ///
  /// In tr, this message translates to:
  /// **'+{minutes} dk'**
  String extendBy(int minutes);

  /// No description provided for @sessionExtended.
  ///
  /// In tr, this message translates to:
  /// **'Süre {minutes} dakika uzatıldı'**
  String sessionExtended(int minutes);

  /// No description provided for @notScannedYet.
  ///
  /// In tr, this message translates to:
  /// **'Katılmayanlar'**
  String get notScannedYet;

  /// No description provided for @markPresent.
  ///
  /// In tr, this message translates to:
  /// **'Geldi işaretle'**
  String get markPresent;

  /// No description provided for @everyonePresent.
  ///
  /// In tr, this message translates to:
  /// **'Herkes katıldı.'**
  String get everyonePresent;

  /// No description provided for @shortcutsHint.
  ///
  /// In tr, this message translates to:
  /// **'Kısayollar: F tam ekran · + 5 dk uzat · Esc tam ekrandan çık'**
  String get shortcutsHint;

  /// No description provided for @errorSessionTooLong.
  ///
  /// In tr, this message translates to:
  /// **'Yoklama en fazla 4 saat sürebilir.'**
  String get errorSessionTooLong;

  /// No description provided for @emptyRequestsHint.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenciler yeni bir telefondan giriş yapmak istediğinde talepleri burada görünür.'**
  String get emptyRequestsHint;

  /// No description provided for @noSessionsHint.
  ///
  /// In tr, this message translates to:
  /// **'Bu şube için ilk yoklamayı al; oturumlar ve katılım burada listelenir.'**
  String get noSessionsHint;

  /// No description provided for @noTeachersHint.
  ///
  /// In tr, this message translates to:
  /// **'Öğretmenler hesaplarını kendileri açamaz; buradan oluşturup giriş bilgilerini paylaş.'**
  String get noTeachersHint;

  /// No description provided for @loading.
  ///
  /// In tr, this message translates to:
  /// **'Yükleniyor'**
  String get loading;

  /// No description provided for @allCoursesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tüm dersler'**
  String get allCoursesTitle;

  /// No description provided for @colTeacher.
  ///
  /// In tr, this message translates to:
  /// **'Öğretmen'**
  String get colTeacher;

  /// No description provided for @colCourse.
  ///
  /// In tr, this message translates to:
  /// **'Ders'**
  String get colCourse;

  /// No description provided for @colSections.
  ///
  /// In tr, this message translates to:
  /// **'Şubeler'**
  String get colSections;

  /// No description provided for @allTeachers.
  ///
  /// In tr, this message translates to:
  /// **'Tüm öğretmenler'**
  String get allTeachers;

  /// No description provided for @searchCoursesHint.
  ///
  /// In tr, this message translates to:
  /// **'Ders kodu veya adı'**
  String get searchCoursesHint;

  /// No description provided for @noCoursesInTerm.
  ///
  /// In tr, this message translates to:
  /// **'Bu dönemde açılmış ders yok.'**
  String get noCoursesInTerm;

  /// No description provided for @transferCourse.
  ///
  /// In tr, this message translates to:
  /// **'Devret'**
  String get transferCourse;

  /// No description provided for @transferCourseTitle.
  ///
  /// In tr, this message translates to:
  /// **'{code} dersini devret'**
  String transferCourseTitle(String code);

  /// No description provided for @transferCourseBody.
  ///
  /// In tr, this message translates to:
  /// **'Ders; şubeleri, öğrencileri ve yoklama geçmişiyle seçtiğin öğretmene geçer. Eski öğretmen bu dersi artık göremez.'**
  String get transferCourseBody;

  /// No description provided for @selectTeacher.
  ///
  /// In tr, this message translates to:
  /// **'Yeni öğretmen'**
  String get selectTeacher;

  /// No description provided for @courseTransferred.
  ///
  /// In tr, this message translates to:
  /// **'{code} dersi {name} adlı öğretmene devredildi'**
  String courseTransferred(String code, String name);

  /// No description provided for @errorTeacherNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Öğretmen bulunamadı veya hesabı kapalı.'**
  String get errorTeacherNotFound;

  /// No description provided for @studentCoursesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu dönemki dersleri'**
  String get studentCoursesTitle;

  /// No description provided for @studentNoCourses.
  ///
  /// In tr, this message translates to:
  /// **'Bu dönem görebildiğin bir derse kayıtlı değil.'**
  String get studentNoCourses;

  /// No description provided for @devicesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Cihazlar'**
  String get devicesTitle;

  /// No description provided for @deviceBoundAt.
  ///
  /// In tr, this message translates to:
  /// **'Bağlandı: {date}'**
  String deviceBoundAt(String date);

  /// No description provided for @deviceRevokedAt.
  ///
  /// In tr, this message translates to:
  /// **'Bırakıldı: {date}'**
  String deviceRevokedAt(String date);

  /// No description provided for @openStudent.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenciyi aç'**
  String get openStudent;

  /// No description provided for @activeSessionBanner.
  ///
  /// In tr, this message translates to:
  /// **'{course} yoklaması açık'**
  String activeSessionBanner(String course);

  /// No description provided for @joinNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi katıl'**
  String get joinNow;

  /// No description provided for @classNow.
  ///
  /// In tr, this message translates to:
  /// **'Şu an derstesin'**
  String get classNow;

  /// No description provided for @classNext.
  ///
  /// In tr, this message translates to:
  /// **'Sıradaki ders'**
  String get classNext;

  /// No description provided for @classTomorrow.
  ///
  /// In tr, this message translates to:
  /// **'Yarın'**
  String get classTomorrow;

  /// No description provided for @minutesLeft.
  ///
  /// In tr, this message translates to:
  /// **'{time} kaldı'**
  String minutesLeft(String time);

  /// No description provided for @startsIn.
  ///
  /// In tr, this message translates to:
  /// **'{time} sonra'**
  String startsIn(String time);

  /// No description provided for @durationHM.
  ///
  /// In tr, this message translates to:
  /// **'{h} sa {m} dk'**
  String durationHM(int h, int m);

  /// No description provided for @durationM.
  ///
  /// In tr, this message translates to:
  /// **'{m} dk'**
  String durationM(int m);

  /// No description provided for @riskOneLeft.
  ///
  /// In tr, this message translates to:
  /// **'{course}: 1 devamsızlık hakkın kaldı'**
  String riskOneLeft(String course);

  /// No description provided for @riskExhausted.
  ///
  /// In tr, this message translates to:
  /// **'{course}: devamsızlık hakkın bitti'**
  String riskExhausted(String course);

  /// No description provided for @riskOver.
  ///
  /// In tr, this message translates to:
  /// **'{course}: devamsızlık sınırını {n} aştın'**
  String riskOver(String course, int n);

  /// No description provided for @riskHint.
  ///
  /// In tr, this message translates to:
  /// **'Kalan derslere katılmaya özen göster.'**
  String get riskHint;

  /// No description provided for @attendanceSummaryTitle.
  ///
  /// In tr, this message translates to:
  /// **'Devam özeti'**
  String get attendanceSummaryTitle;

  /// No description provided for @overallAttendance.
  ///
  /// In tr, this message translates to:
  /// **'Genel katılım'**
  String get overallAttendance;

  /// No description provided for @sessionsCount.
  ///
  /// In tr, this message translates to:
  /// **'{n} oturum'**
  String sessionsCount(int n);

  /// No description provided for @calendarTitle.
  ///
  /// In tr, this message translates to:
  /// **'Takvim'**
  String get calendarTitle;

  /// No description provided for @calendarMixed.
  ///
  /// In tr, this message translates to:
  /// **'Bazılarına katıldın'**
  String get calendarMixed;

  /// No description provided for @joinWithQr.
  ///
  /// In tr, this message translates to:
  /// **'QR ile katıl'**
  String get joinWithQr;

  /// No description provided for @joinQrTitle.
  ///
  /// In tr, this message translates to:
  /// **'Derse katılım QR\'ı'**
  String get joinQrTitle;

  /// No description provided for @joinQrHint.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenciler uygulamada Ders Ekle → QR ile katıl\'a dokunup bu kodu okutarak bu şubeye katılır.'**
  String get joinQrHint;

  /// No description provided for @scanJoinTitle.
  ///
  /// In tr, this message translates to:
  /// **'Katılım QR\'ını okut'**
  String get scanJoinTitle;

  /// No description provided for @joinQrInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Bu bir derse katılım QR\'ı değil.'**
  String get joinQrInvalid;

  /// No description provided for @joinQrNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Bu QR\'daki şube artık açık değil.'**
  String get joinQrNotFound;

  /// No description provided for @joinQrInAttendance.
  ///
  /// In tr, this message translates to:
  /// **'Bu bir derse katılım QR\'ı. Derse katılmak için Ders Ekle → QR ile katıl\'ı kullan.'**
  String get joinQrInAttendance;

  /// No description provided for @notificationsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler'**
  String get notificationsTitle;

  /// No description provided for @notificationsEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Henüz bildirim yok.'**
  String get notificationsEmpty;

  /// No description provided for @notificationsHint.
  ///
  /// In tr, this message translates to:
  /// **'Yoklama başlangıçları, devamsızlık uyarıları ve talep sonuçları burada listelenir.'**
  String get notificationsHint;

  /// No description provided for @forgotPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifremi unuttum'**
  String get forgotPassword;

  /// No description provided for @forgotPasswordTitle.
  ///
  /// In tr, this message translates to:
  /// **'Şifreni mi unuttun?'**
  String get forgotPasswordTitle;

  /// No description provided for @forgotPasswordBody.
  ///
  /// In tr, this message translates to:
  /// **'Şifreni dersinin öğretmeni ya da sistem yöneticisi sıfırlayabilir; senin için geçici bir şifre oluşturur. Giriş yaptıktan sonra Profil → Şifre değiştir\'den kendi şifreni belirle.\n\nÖğretmensen sistem yöneticisine başvur.'**
  String get forgotPasswordBody;

  /// No description provided for @notificationsSection.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler'**
  String get notificationsSection;

  /// No description provided for @remindersTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ders hatırlatıcısı'**
  String get remindersTitle;

  /// No description provided for @remindersSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Ders başlamadan 10 dakika önce bildirim gönder'**
  String get remindersSubtitle;

  /// No description provided for @remindersDenied.
  ///
  /// In tr, this message translates to:
  /// **'Bildirim izni verilmedi. Telefonun ayarlarından açabilirsin.'**
  String get remindersDenied;

  /// No description provided for @reminderTitle.
  ///
  /// In tr, this message translates to:
  /// **'{course} 10 dakika sonra başlıyor'**
  String reminderTitle(String course);

  /// No description provided for @reminderBody.
  ///
  /// In tr, this message translates to:
  /// **'{time} · {place}'**
  String reminderBody(String time, String place);

  /// No description provided for @errorOtherSection.
  ///
  /// In tr, this message translates to:
  /// **'Bu derste başka bir şubeye kayıtlısın. Kendi şubenin yoklamasına katıl.'**
  String get errorOtherSection;

  /// No description provided for @scanEnrolledSuccess.
  ///
  /// In tr, this message translates to:
  /// **'{course} dersine kaydoldun ve yoklaman alındı'**
  String scanEnrolledSuccess(String course);

  /// No description provided for @scanBackfilledAbsences.
  ///
  /// In tr, this message translates to:
  /// **'{n, plural, other{Önceki {n} oturum devamsızlık olarak yazıldı}}'**
  String scanBackfilledAbsences(int n);

  /// No description provided for @qrAutoEnrollLabel.
  ///
  /// In tr, this message translates to:
  /// **'QR ile otomatik kayıt'**
  String get qrAutoEnrollLabel;

  /// No description provided for @qrAutoEnrollHelper.
  ///
  /// In tr, this message translates to:
  /// **'Kayıtlı olmayan öğrenci yoklama QR\'ını okutunca derse kaydedilir; önceki oturumlar devamsızlık sayılır.'**
  String get qrAutoEnrollHelper;

  /// No description provided for @qrAutoEnrollOn.
  ///
  /// In tr, this message translates to:
  /// **'QR ile otomatik kayıt: açık'**
  String get qrAutoEnrollOn;

  /// No description provided for @qrAutoEnrollOff.
  ///
  /// In tr, this message translates to:
  /// **'QR ile otomatik kayıt: kapalı'**
  String get qrAutoEnrollOff;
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
