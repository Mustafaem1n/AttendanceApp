// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Yoklama';

  @override
  String get loginTitle => 'Giriş Yap';

  @override
  String get loginSubtitle => 'QR ile hızlı yoklama';

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get themeLabel => 'Tema';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get languageLabel => 'Dil';

  @override
  String get comingSoon => 'Yakında';

  @override
  String get identifierLabel => 'E-posta veya öğrenci no';

  @override
  String get passwordLabel => 'Şifre';

  @override
  String get passwordConfirmLabel => 'Şifre (tekrar)';

  @override
  String get firstNameLabel => 'Ad';

  @override
  String get lastNameLabel => 'Soyad';

  @override
  String get studentNoLabel => 'Öğrenci no';

  @override
  String get emailLabel => 'Öğrenci e-postası';

  @override
  String get showPassword => 'Şifreyi göster';

  @override
  String get hidePassword => 'Şifreyi gizle';

  @override
  String get noAccount => 'Hesabın yok mu?';

  @override
  String get registerAction => 'Kayıt ol';

  @override
  String get registerTitle => 'Öğrenci Kaydı';

  @override
  String get registerInfo =>
      'Hesabın, giriş yaptığın ilk cihaza bağlanır. Cihaz değiştirmek için öğretmen onayı gerekir.';

  @override
  String get haveAccount => 'Zaten hesabın var mı?';

  @override
  String get validationRequired => 'Bu alan zorunlu';

  @override
  String get validationEmail => 'Geçerli bir e-posta gir';

  @override
  String get validationStudentNo => 'Yalnızca harf ve rakam, 3-32 karakter';

  @override
  String get validationPasswordLength => 'Şifre en az 8 karakter olmalı';

  @override
  String get validationPasswordMatch => 'Şifreler eşleşmiyor';

  @override
  String get deviceMismatchTitle => 'Farklı cihaz';

  @override
  String get deviceMismatchBody =>
      'Hesabın başka bir cihaza bağlı. Bu cihazdan giriş yapabilmek için dersinin öğretmeninden onay istemelisin.';

  @override
  String get deviceMismatchReinstallHint =>
      'Uygulamayı silip yeniden yüklediysen bu cihaz da yeni cihaz sayılır.';

  @override
  String get backToLogin => 'Girişe dön';

  @override
  String homeWelcome(String name) {
    return 'Merhaba, $name';
  }

  @override
  String get roleStudent => 'Öğrenci';

  @override
  String get roleTeacher => 'Öğretmen';

  @override
  String get roleSuperAdmin => 'Sistem yöneticisi';

  @override
  String get profileLabel => 'Profil';

  @override
  String get logoutAction => 'Çıkış yap';

  @override
  String get logoutConfirmBody => 'Çıkış yapsan da hesabın bu cihaza bağlı kalır.';

  @override
  String get cancel => 'Vazgeç';

  @override
  String get errorInvalidCredentials => 'E-posta/öğrenci no veya şifre hatalı.';

  @override
  String get errorDeviceTaken =>
      'Bu cihaz başka bir öğrenci hesabına bağlı. Her cihazda yalnızca bir öğrenci hesabı kullanılabilir.';

  @override
  String get errorDeviceMismatch => 'Hesabın başka bir cihaza bağlı.';

  @override
  String get errorEmailTaken => 'Bu e-posta ile kayıtlı bir hesap var.';

  @override
  String get errorStudentNoTaken => 'Bu öğrenci numarası ile kayıtlı bir hesap var.';

  @override
  String get errorPlatformNotAllowed => 'Öğrenciler yalnızca mobil uygulamadan giriş yapabilir.';

  @override
  String get errorAccountDisabled => 'Hesabın devre dışı bırakılmış.';

  @override
  String get errorSessionExpired => 'Oturumun sona erdi, lütfen tekrar giriş yap.';

  @override
  String get errorValidation => 'Girilen bilgileri kontrol et.';

  @override
  String get errorNetwork => 'Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.';

  @override
  String get errorUnknown => 'Beklenmeyen bir hata oluştu.';

  @override
  String get deviceRequestMessageLabel => 'Öğretmenine kısa bir açıklama yaz';

  @override
  String get deviceRequestMessageHint => 'Örn. Telefonum bozuldu, yenisini aldım.';

  @override
  String get deviceRequestSend => 'Talebi gönder';

  @override
  String get deviceRequestPendingTitle => 'Talebin onay bekliyor';

  @override
  String get deviceRequestPendingBody =>
      'Dersinin öğretmeni talebini onayladığında bu cihazdan giriş yapabileceksin. Bu ekran otomatik olarak güncellenir.';

  @override
  String get deviceRequestApprovedTitle => 'Talebin onaylandı';

  @override
  String get deviceRequestApprovedBody =>
      'Artık bu cihazdan giriş yapabilirsin. Eski cihazındaki oturum kapatıldı.';

  @override
  String get deviceRequestRejectedTitle => 'Talebin reddedildi';

  @override
  String get deviceRequestRejectedBody =>
      'Öğretmenin talebini onaylamadı. Açıklamanı güncelleyip yeniden gönderebilirsin.';

  @override
  String get deviceRequestSendAgain => 'Yeni talep gönder';

  @override
  String get deviceRequestEditMessage => 'Mesajı düzenle';

  @override
  String get deviceRequestYourMessage => 'Mesajın';

  @override
  String deviceRequestSentAt(String date) {
    return 'Gönderildi: $date';
  }

  @override
  String get deviceRequestExpired =>
      'Talep oturumunun süresi doldu. Durumu görmek için tekrar giriş yap.';

  @override
  String get deviceRequestPendingBanner => 'Bekleyen bir cihaz değişikliği talebin var.';

  @override
  String get deviceRequestViewStatus => 'Durumu gör';

  @override
  String get refresh => 'Yenile';

  @override
  String get retry => 'Tekrar dene';

  @override
  String get deviceRequestsTitle => 'Cihaz talepleri';

  @override
  String get deviceRequestsPending => 'Bekleyen';

  @override
  String get deviceRequestsAll => 'Tümü';

  @override
  String get deviceRequestsEmpty => 'Bekleyen cihaz talebi yok.';

  @override
  String get deviceRequestsEmptyAll => 'Henüz cihaz talebi yok.';

  @override
  String get oldDevice => 'Eski cihaz';

  @override
  String get newDevice => 'Yeni cihaz';

  @override
  String get noDevice => 'Bağlı cihaz yok';

  @override
  String get approve => 'Onayla';

  @override
  String get reject => 'Reddet';

  @override
  String get approveConfirmTitle => 'Cihaz değişikliği onaylansın mı?';

  @override
  String approveConfirmBody(String name) {
    return '$name adlı öğrencinin eski cihazındaki oturumu kapatılacak ve hesabı yeni cihaza bağlanacak.';
  }

  @override
  String get rejectConfirmTitle => 'Talep reddedilsin mi?';

  @override
  String get requestApproved => 'Talep onaylandı';

  @override
  String get requestRejected => 'Talep reddedildi';

  @override
  String get statusPending => 'Bekliyor';

  @override
  String get statusApproved => 'Onaylandı';

  @override
  String get statusRejected => 'Reddedildi';

  @override
  String decidedBy(String name, String date) {
    return '$name · $date';
  }

  @override
  String get errorDeviceRequestPending => 'Bu cihaz için gönderdiğin talep onay bekliyor.';

  @override
  String get errorRequestAlreadyDecided => 'Bu talep zaten karara bağlanmış.';

  @override
  String get errorNotFound => 'Kayıt bulunamadı.';

  @override
  String get errorForbidden => 'Bu işlem için yetkin yok.';
}
