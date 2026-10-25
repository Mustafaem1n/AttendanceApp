// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Attendance Control';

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

  @override
  String get termNone => 'Aktif dönem yok';

  @override
  String get termNoneHint =>
      'Ders açılabilmesi için sistem yöneticisinin bir dönemi aktif yapması gerekiyor.';

  @override
  String get takeAttendance => 'Yoklama Al';

  @override
  String get joinAttendance => 'Yoklamaya Katıl';

  @override
  String get noOpenSession => 'Şu an açık yoklama yok';

  @override
  String get myCourses => 'Derslerim';

  @override
  String get addCourse => 'Ders Ekle';

  @override
  String get newCourse => 'Yeni ders';

  @override
  String get editCourse => 'Dersi düzenle';

  @override
  String get addSection => 'Şube ekle';

  @override
  String get editSection => 'Şubeyi düzenle';

  @override
  String get courseNameLabel => 'Ders adı';

  @override
  String get courseCodeLabel => 'Ders kodu';

  @override
  String get courseCodeHint => 'Örn. MAT101';

  @override
  String get sectionLabel => 'Şube';

  @override
  String get sectionHint => 'Örn. 1 — şubesizse boş bırak';

  @override
  String get classroomLabel => 'Derslik';

  @override
  String get classroomHint => 'Örn. B-204';

  @override
  String get slotsLabel => 'Gün ve saatler';

  @override
  String get addSlot => 'Gün/saat ekle';

  @override
  String get removeSlot => 'Bu satırı kaldır';

  @override
  String get dayLabel => 'Gün';

  @override
  String get startLabel => 'Başlangıç';

  @override
  String get endLabel => 'Bitiş';

  @override
  String get save => 'Kaydet';

  @override
  String get delete => 'Sil';

  @override
  String get edit => 'Düzenle';

  @override
  String get validationCourseCode => 'Harf, rakam veya tire; 2-16 karakter';

  @override
  String get validationTimeOrder => 'Bitiş saati başlangıçtan sonra olmalı';

  @override
  String get conflictTitle => 'Bu saatlerde başka dersin var:';

  @override
  String get conflictSelf => 'Formdaki saatler birbiriyle çakışıyor';

  @override
  String get noSection => 'Şubesiz';

  @override
  String sectionName(String name) {
    return 'Şube $name';
  }

  @override
  String studentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count öğrenci',
      zero: 'Öğrenci yok',
    );
    return '$_temp0';
  }

  @override
  String get noCoursesTeacher => 'Henüz dersin yok. İlk dersini ekleyerek başla.';

  @override
  String get noCoursesStudent =>
      'Henüz hiçbir derse kayıtlı değilsin. Ders kodunu aratarak katılabilirsin.';

  @override
  String get scheduleEmptyDay => 'Bu gün dersin yok';

  @override
  String get deleteCourse => 'Dersi sil';

  @override
  String get deleteSection => 'Şubeyi sil';

  @override
  String deleteCourseConfirm(String code) {
    return '$code dersi ve tüm şubeleri silinsin mi? Öğrencisi olmuş şubeler silinmez, arşivlenir.';
  }

  @override
  String get deleteSectionConfirm =>
      'Bu şube silinsin mi? Öğrencisi olduysa silinmez, arşivlenir ve öğrenciler dersten çıkarılır.';

  @override
  String get resultDeleted => 'Silindi';

  @override
  String get resultArchived => 'Geçmiş kaydı olduğu için arşivlendi';

  @override
  String get students => 'Öğrenciler';

  @override
  String get noStudents => 'Bu şubede henüz öğrenci yok.';

  @override
  String get searchCourseHint => 'Ders kodu (örn. MAT101)';

  @override
  String get searchNoResults => 'Bu kodla açılmış ders bulunamadı.';

  @override
  String get searchMinChars => 'Aramak için ders kodunun en az 2 karakterini yaz.';

  @override
  String get join => 'Katıl';

  @override
  String get joined => 'Kayıtlısın';

  @override
  String joinConfirm(String course) {
    return '$course dersine katılmak istiyor musun?';
  }

  @override
  String get joinedSnack => 'Derse katıldın';

  @override
  String get leaveCourse => 'Dersten ayrıl';

  @override
  String leaveConfirm(String code) {
    return '$code dersinden ayrılmak istiyor musun? Yoklama geçmişin korunur.';
  }

  @override
  String get leftSnack => 'Dersten ayrıldın';

  @override
  String get otherSectionEnrolled =>
      'Bu derste başka bir şubeye kayıtlısın. Şube değiştirmek için önce Derslerim\'den ayrıl.';

  @override
  String get saved => 'Kaydedildi';

  @override
  String get termsTitle => 'Dönemler';

  @override
  String get teachersTitle => 'Öğretmenler';

  @override
  String get newTerm => 'Yeni dönem';

  @override
  String get editTerm => 'Dönemi düzenle';

  @override
  String get termNameLabel => 'Dönem adı';

  @override
  String get termNameHint => 'Örn. 2026-2027 Güz';

  @override
  String get startDateLabel => 'Başlangıç tarihi';

  @override
  String get endDateLabel => 'Bitiş tarihi';

  @override
  String get makeActive => 'Aktif dönem yap';

  @override
  String get activeBadge => 'Aktif';

  @override
  String get noTerms => 'Henüz dönem yok. Ders açılabilmesi için bir dönem oluşturup aktif yap.';

  @override
  String get newTeacher => 'Yeni öğretmen';

  @override
  String get noTeachers => 'Henüz öğretmen hesabı yok.';

  @override
  String get teacherCreated => 'Öğretmen hesabı oluşturuldu';

  @override
  String get teacherEmailLabel => 'E-posta';

  @override
  String get initialPasswordLabel => 'Geçici şifre';

  @override
  String get validationDateOrder => 'Bitiş tarihi başlangıçtan sonra olmalı';

  @override
  String get errorNoActiveTerm =>
      'Aktif dönem yok. Sistem yöneticisinin bir dönemi aktif yapması gerekiyor.';

  @override
  String get errorScheduleConflict => 'Bu saatlerde başka bir dersin var.';

  @override
  String get errorSectionNameTaken => 'Bu derste aynı adlı bir şube zaten var.';

  @override
  String get errorCourseCodeTaken => 'Bu kodla bir dersin zaten var.';

  @override
  String get errorAlreadyEnrolled => 'Bu derste zaten bir şubeye kayıtlısın.';

  @override
  String get errorTermClosed => 'Geçmiş dönemin derslerinde değişiklik yapılamaz.';

  @override
  String get errorTermNameTaken => 'Bu adla bir dönem zaten var.';

  @override
  String get errorSectionArchived => 'Arşivlenmiş şube düzenlenemez.';

  @override
  String get startAttendanceTitle => 'Yoklama başlat';

  @override
  String get openSessionExists => 'Açık yoklaman var';

  @override
  String get backToQr => 'QR ekranına dön';

  @override
  String get detectedCourse => 'Şu anki dersin';

  @override
  String get noMatchHint => 'Şu an programında ders görünmüyor. Yoklama alacağın şubeyi seç.';

  @override
  String get multipleMatchHint => 'Birden fazla ders eşleşti. Yoklama alacağın şubeyi seç.';

  @override
  String get change => 'Değiştir';

  @override
  String get chooseSection => 'Şube seç';

  @override
  String get durationQuestion => 'Yoklama kaç dakika açık kalsın?';

  @override
  String minutesShort(int n) {
    return '$n dk';
  }

  @override
  String get custom => 'Özel';

  @override
  String get customDurationTitle => 'Süre (dakika)';

  @override
  String get validationDuration => '1 ile 180 arasında bir sayı gir';

  @override
  String get start => 'Başlat';

  @override
  String presentOf(int present, int total) {
    return '$present / $total katıldı';
  }

  @override
  String remaining(String time) {
    return '$time kaldı';
  }

  @override
  String get finish => 'Bitir';

  @override
  String get finishConfirmTitle => 'Yoklama bitirilsin mi?';

  @override
  String get finishConfirmBody => 'Katılmayan öğrenciler \"Gelmedi\" olarak kaydedilecek.';

  @override
  String get projection => 'Tam ekran';

  @override
  String get exitProjection => 'Tam ekrandan çık';

  @override
  String get participantsTitle => 'Katılanlar';

  @override
  String get noParticipantsYet => 'Henüz katılan yok';

  @override
  String get liveDisconnected => 'Canlı bağlantı koptu, yeniden bağlanılıyor…';

  @override
  String get sessionClosedTitle => 'Yoklama kapandı';

  @override
  String sessionClosedSummary(int present, int absent) {
    return '$present öğrenci katıldı, $absent öğrenci gelmedi.';
  }

  @override
  String get backToHome => 'Ana sayfaya dön';

  @override
  String activeSessionCaption(String course) {
    return '$course yoklaması açık';
  }

  @override
  String get alreadyJoinedCaption => 'Bu yoklamaya katıldın ✓';

  @override
  String get scanTitle => 'QR okut';

  @override
  String get scanHint => 'Tahtadaki QR kodu çerçevenin içine getir';

  @override
  String get torch => 'Flaş';

  @override
  String get cameraDenied => 'Kamera izni verilmedi. QR okutmak için ayarlardan kamera iznini aç.';

  @override
  String get openSettings => 'Ayarları aç';

  @override
  String get cameraError => 'Kamera açılamadı.';

  @override
  String scanSuccess(String course) {
    return '$course yoklamasına katıldın';
  }

  @override
  String get scanAgain => 'Tekrar okut';

  @override
  String get errorQrExpired => 'QR kodunun süresi doldu, tekrar okut.';

  @override
  String get errorQrInvalid => 'Bu bir yoklama QR kodu değil.';

  @override
  String get errorSessionClosed => 'Bu yoklama kapandı.';

  @override
  String get errorNotEnrolled => 'Bu derse kayıtlı değilsin.';

  @override
  String get errorAlreadyMarked => 'Bu yoklamaya zaten katıldın.';

  @override
  String get errorSessionAlreadyOpen => 'Bu şube için zaten açık bir yoklama var.';

  @override
  String get errorRateLimited => 'Çok fazla deneme yaptın. Biraz bekleyip tekrar dene.';

  @override
  String get errorScanDevice => 'Yetkisiz cihaz: hesabın başka bir cihaza bağlı.';

  @override
  String absenceUsage(int absent, int limit) {
    return '$absent / $limit devamsızlık';
  }

  @override
  String remainingRights(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hak kaldı',
      zero: 'Devamsızlık hakkın kalmadı',
    );
    return '$_temp0';
  }

  @override
  String overLimit(int n) {
    return 'Sınır aşıldı ($n fazla)';
  }

  @override
  String get statTotal => 'Oturum';

  @override
  String get statPresent => 'Geldi';

  @override
  String get statAbsent => 'Gelmedi';

  @override
  String get statRemaining => 'Kalan hak';

  @override
  String get notYet => 'Okutmadı';

  @override
  String get sessionHistory => 'Oturum geçmişi';

  @override
  String get noSessionsYet => 'Henüz yoklama yapılmadı.';

  @override
  String editedBy(String name) {
    return '$name değiştirdi';
  }

  @override
  String get manualBadge => 'elle düzeltildi';

  @override
  String get tabSessions => 'Oturumlar';

  @override
  String get participationRate => 'Katılım oranı';

  @override
  String get sessionOpenBadge => 'Açık';

  @override
  String get tapToToggle => 'Durumu değiştirmek için öğrenciye dokun.';

  @override
  String markedPresent(String name) {
    return '$name: Geldi olarak değiştirildi';
  }

  @override
  String markedAbsent(String name) {
    return '$name: Gelmedi olarak değiştirildi';
  }

  @override
  String get undo => 'Geri al';

  @override
  String get absenceLimitField => 'Devamsızlık hakkı (opsiyonel)';

  @override
  String get absenceLimitHint => 'Örn. 4 — boş bırakırsan sınır olmaz';

  @override
  String get absenceLimitHelper =>
      'Açtığın her yoklama 1 oturum sayılır; gelmeyenin hakkı 1 düşer.';

  @override
  String get validationAbsenceLimit => '0 ile 500 arasında bir sayı gir';

  @override
  String absenceLimitInfo(int n) {
    return 'Devamsızlık hakkı: $n';
  }

  @override
  String get noAbsenceLimit => 'Devamsızlık sınırı yok';

  @override
  String absenceCountOnly(int absent, int held) {
    return '$absent devamsızlık · $held oturum';
  }

  @override
  String studentLimitInfo(int n) {
    return 'Bu derste $n devamsızlık hakkın var. Açılan her yoklamaya katılmazsan 1 hak düşer.';
  }

  @override
  String get studentNoLimitInfo =>
      'Bu derste devamsızlık sınırı yok; katılmadığın yoklamalar yine kaydedilir.';

  @override
  String get navHome => 'Ana sayfa';

  @override
  String get navSchedule => 'Ders programım';

  @override
  String get navProfile => 'Profil';

  @override
  String get today => 'Bugün';

  @override
  String get accountSection => 'Hesap';

  @override
  String get appearanceSection => 'Görünüm';

  @override
  String get changeEmail => 'E-postayı değiştir';

  @override
  String get changePassword => 'Şifreyi değiştir';

  @override
  String get currentPasswordLabel => 'Mevcut şifre';

  @override
  String get newPasswordLabel => 'Yeni şifre';

  @override
  String get newEmailLabel => 'Yeni e-posta';

  @override
  String get emailChanged => 'E-posta adresin güncellendi';

  @override
  String get passwordChanged => 'Şifren güncellendi. Diğer cihazlardaki oturumlar kapatıldı.';

  @override
  String get deviceTransferTitle => 'Cihaz değişikliği talebi';

  @override
  String get deviceTransferInfo =>
      'Yeni bir telefona geçeceksen sebebini yaz. Sistem yöneticisi onaylarsa önce bu cihazdan çıkış yapar, sonra yeni cihazında bir kez giriş yapabilirsin. Hesabın aynı anda yalnızca tek cihazda açık olabilir.';

  @override
  String get deviceTransferReasonLabel => 'Sebep';

  @override
  String get deviceTransferReasonHint => 'Örn. Yeni telefon aldım, eskisini kullanmayacağım.';

  @override
  String get deviceTransferSend => 'Talebi gönder';

  @override
  String get deviceTransferUpdate => 'Sebebi güncelle';

  @override
  String get deviceTransferSent => 'Talebin sistem yöneticisine iletildi';

  @override
  String get transferPending => 'Talebin onay bekliyor';

  @override
  String get transferPendingBody =>
      'Sistem yöneticisi onaylayınca burada göreceksin. İstersen sebebini güncelleyebilirsin.';

  @override
  String get transferApproved => 'Talebin onaylandı';

  @override
  String get transferApprovedBody =>
      'Önce bu cihazdan çıkış yap, sonra yeni cihazında giriş yap. İzin yalnızca bir kez kullanılabilir.';

  @override
  String get logoutNow => 'Bu cihazdan çıkış yap';

  @override
  String get transferUsed => 'Cihaz değişikliği tamamlandı';

  @override
  String transferUsedBody(String device) {
    return 'Hesabın $device cihazına geçirildi.';
  }

  @override
  String get transferRejected => 'Talebin reddedildi';

  @override
  String get transferRejectedBody => 'Yeni bir sebep yazarak tekrar talep gönderebilirsin.';

  @override
  String get requestsTitle => 'Talepler';

  @override
  String get kindTransfer => 'Cihaz değiştirme izni';

  @override
  String get kindNewDevice => 'Yeni cihazdan giriş';

  @override
  String get newDeviceNotYet => 'Öğrenci izni kullanınca belli olacak';

  @override
  String approveTransferBody(String name) {
    return '$name adlı öğrenciye tek seferlik başka cihazdan giriş izni verilecek. Öğrenci mevcut cihazından çıkış yapınca yeni cihazında giriş yapabilir.';
  }

  @override
  String get transferUsedAt => 'İzin kullanıldı';

  @override
  String get errorLogoutRequired =>
      'Yeni cihazdan girebilmek için önce eski cihazından çıkış yapmalısın.';

  @override
  String get errorWrongPassword => 'Mevcut şifre hatalı.';

  @override
  String get errorTransferAlreadyApproved => 'Onaylanmış ve henüz kullanmadığın bir iznin var.';

  @override
  String get superAdminDecides =>
      'Bu talebi sistem yöneticisi onaylar; sen yalnızca görüntüleyebilirsin.';

  @override
  String get errorSuperAdminOnly => 'Bu talebi yalnızca sistem yöneticisi onaylayabilir.';

  @override
  String get exportTitle => 'Dışa aktar';

  @override
  String get exportScope => 'Kapsam';

  @override
  String get allSections => 'Tüm şubeler';

  @override
  String get dateRange => 'Tarih aralığı';

  @override
  String get wholeTerm => 'Tüm dönem';

  @override
  String get formatLabel => 'Biçim';

  @override
  String get formatXlsx => 'Excel (XLSX)';

  @override
  String get formatCsv => 'CSV';

  @override
  String get exportAction => 'Dışa aktar';

  @override
  String exportReady(String name) {
    return 'Dosya hazır: $name';
  }

  @override
  String get exportInfo =>
      'Öğrenciler satırlarda, kapanmış yoklamalar sütunlarda: + geldi, − gelmedi. Excel\'de hücreler yeşil/kırmızı renklendirilir.';

  @override
  String get errorInvalidDateRange => 'Başlangıç tarihi bitişten sonra olamaz.';

  @override
  String get usersTitle => 'Kullanıcılar';

  @override
  String get usersSearchHint => 'Ad, e-posta veya öğrenci no';

  @override
  String get usersNoResults => 'Eşleşen kullanıcı yok.';

  @override
  String get filterAll => 'Tümü';

  @override
  String get accountDisabledBadge => 'Devre dışı';

  @override
  String get resetPassword => 'Şifreyi sıfırla';

  @override
  String resetPasswordConfirm(String name) {
    return '$name için geçici şifre oluşturulsun mu?';
  }

  @override
  String get resetPasswordBody =>
      'Mevcut şifre geçersiz olur ve tüm cihazlardaki oturumlar kapanır. Cihaz bağlantısı değişmez.';

  @override
  String get tempPasswordTitle => 'Geçici şifre';

  @override
  String tempPasswordInfo(String name) {
    return 'Bu şifre yalnızca şimdi gösterilir. $name ile paylaş; giriş yaptıktan sonra Profil\'den kendi şifresini belirlemeli.';
  }

  @override
  String get copy => 'Kopyala';

  @override
  String get copied => 'Kopyalandı';

  @override
  String get done => 'Tamam';

  @override
  String get disableAccount => 'Hesabı devre dışı bırak';

  @override
  String get enableAccount => 'Hesabı etkinleştir';

  @override
  String disableAccountConfirm(String name) {
    return '$name giriş yapamayacak ve açık oturumları kapanacak. Dersleri ve yoklama geçmişi korunur; hesap yeniden etkinleştirilebilir.';
  }

  @override
  String get accountDisabledDone => 'Hesap devre dışı bırakıldı';

  @override
  String get accountEnabledDone => 'Hesap etkinleştirildi';

  @override
  String get errorCannotManageSelf => 'Kendi hesabın için Profil\'i kullan.';

  @override
  String get deleteStudent => 'Öğrenciyi sil';

  @override
  String deleteStudentConfirm(String name) {
    return '$name kalıcı olarak silinsin mi?';
  }

  @override
  String get deleteStudentBody =>
      'Öğrencinin hesabı, tüm yoklama kayıtları, ders kayıtları, cihazları ve talepleri silinir. Bu işlem geri alınamaz; yalnızca hesabı kapatmak için \"Hesabı devre dışı bırak\"ı kullan.';

  @override
  String get studentDeleted => 'Öğrenci silindi';

  @override
  String get errorOnlyStudentsDeletable => 'Öğretmen hesapları silinmez, devre dışı bırakılır.';

  @override
  String get navOverview => 'Genel bakış';

  @override
  String get dashboardOpenSessions => 'Açık yoklamalar';

  @override
  String get dashboardToday => 'Bugünkü dersler';

  @override
  String get dashboardNoClassesToday => 'Bugün programında ders yok.';

  @override
  String get dashboardNow => 'Şimdi';

  @override
  String get dashboardNext => 'Sıradaki';

  @override
  String get dashboardDone => 'Bitti';

  @override
  String get dashboardAtRisk => 'Devamsızlık riski';

  @override
  String get dashboardNoAtRisk => 'Hakkı azalan öğrenci yok.';

  @override
  String get dashboardRecent => 'Son yoklamalar';

  @override
  String get dashboardNoRecent =>
      'Henüz kapanmış yoklama yok. İlk yoklamayı aldığında katılım burada görünür.';

  @override
  String get dashboardParticipation => 'Katılım oranı';

  @override
  String get statsActiveTerm => 'Aktif dönem';

  @override
  String get statsTeachers => 'Öğretmen';

  @override
  String get statsStudents => 'Öğrenci';

  @override
  String get statsCourses => 'Ders (bu dönem)';

  @override
  String get statsSessionsToday => 'Bugünkü yoklama';

  @override
  String get statsOpenSessions => 'Açık yoklama';

  @override
  String get statsPendingRequests => 'Bekleyen talep';

  @override
  String get statsDisabled => 'Devre dışı hesap';

  @override
  String get systemOverview => 'Sistem özeti';

  @override
  String get viewAll => 'Tümü';

  @override
  String get createTerm => 'Dönem oluştur';

  @override
  String get termNoneHintTeacher =>
      'Ders açabilmen için sistem yöneticisinin bir dönemi aktif yapması gerekiyor.';

  @override
  String get studentsSearchHint => 'Ad veya numara ara';

  @override
  String get onlyAtRisk => 'Yalnızca riskli';

  @override
  String get colStudent => 'Öğrenci';

  @override
  String get colStudentNo => 'Numara';

  @override
  String get colEmail => 'E-posta';

  @override
  String get colRole => 'Rol';

  @override
  String get colStatus => 'Durum';

  @override
  String get attendanceTable => 'Devam tablosu';

  @override
  String get matrixEmpty => 'Henüz kapanmış yoklama yok. Tablo ilk yoklamadan sonra dolar.';

  @override
  String get matrixHint =>
      'Hücreye tıklayarak Geldi ↔ Gelmedi değiştir. Değişiklikler kaydedilir ve geri alınabilir.';

  @override
  String get matrixNotInSection => 'Bu oturumda şubede değildi';

  @override
  String noStudentsHint(String code) {
    return 'Öğrenciler uygulamada $code kodunu aratarak bu şubeye katılır.';
  }

  @override
  String get noMatchingStudents => 'Filtreye uyan öğrenci yok.';

  @override
  String selectedCount(int count) {
    return '$count seçili';
  }

  @override
  String bulkDisableConfirm(int count) {
    return '$count hesap devre dışı bırakılsın mı?';
  }

  @override
  String bulkDone(int count) {
    return '$count hesap güncellendi';
  }

  @override
  String get previousPage => 'Önceki sayfa';

  @override
  String get nextPage => 'Sonraki sayfa';

  @override
  String pageLabel(int page) {
    return 'Sayfa $page';
  }

  @override
  String get extendTime => 'Süreyi uzat';

  @override
  String extendBy(int minutes) {
    return '+$minutes dk';
  }

  @override
  String sessionExtended(int minutes) {
    return 'Süre $minutes dakika uzatıldı';
  }

  @override
  String get notScannedYet => 'Katılmayanlar';

  @override
  String get markPresent => 'Geldi işaretle';

  @override
  String get everyonePresent => 'Herkes katıldı.';

  @override
  String get shortcutsHint => 'Kısayollar: F tam ekran · + 5 dk uzat · Esc tam ekrandan çık';

  @override
  String get errorSessionTooLong => 'Yoklama en fazla 4 saat sürebilir.';

  @override
  String get emptyRequestsHint =>
      'Öğrenciler yeni bir telefondan giriş yapmak istediğinde talepleri burada görünür.';

  @override
  String get noSessionsHint =>
      'Bu şube için ilk yoklamayı al; oturumlar ve katılım burada listelenir.';

  @override
  String get noTeachersHint =>
      'Öğretmenler hesaplarını kendileri açamaz; buradan oluşturup giriş bilgilerini paylaş.';

  @override
  String get loading => 'Yükleniyor';

  @override
  String get allCoursesTitle => 'Tüm dersler';

  @override
  String get colTeacher => 'Öğretmen';

  @override
  String get colCourse => 'Ders';

  @override
  String get colSections => 'Şubeler';

  @override
  String get allTeachers => 'Tüm öğretmenler';

  @override
  String get searchCoursesHint => 'Ders kodu veya adı';

  @override
  String get noCoursesInTerm => 'Bu dönemde açılmış ders yok.';

  @override
  String get transferCourse => 'Devret';

  @override
  String transferCourseTitle(String code) {
    return '$code dersini devret';
  }

  @override
  String get transferCourseBody =>
      'Ders; şubeleri, öğrencileri ve yoklama geçmişiyle seçtiğin öğretmene geçer. Eski öğretmen bu dersi artık göremez.';

  @override
  String get selectTeacher => 'Yeni öğretmen';

  @override
  String courseTransferred(String code, String name) {
    return '$code dersi $name adlı öğretmene devredildi';
  }

  @override
  String get errorTeacherNotFound => 'Öğretmen bulunamadı veya hesabı kapalı.';

  @override
  String get studentCoursesTitle => 'Bu dönemki dersleri';

  @override
  String get studentNoCourses => 'Bu dönem görebildiğin bir derse kayıtlı değil.';

  @override
  String get devicesTitle => 'Cihazlar';

  @override
  String deviceBoundAt(String date) {
    return 'Bağlandı: $date';
  }

  @override
  String deviceRevokedAt(String date) {
    return 'Bırakıldı: $date';
  }

  @override
  String get openStudent => 'Öğrenciyi aç';

  @override
  String activeSessionBanner(String course) {
    return '$course yoklaması açık';
  }

  @override
  String get joinNow => 'Şimdi katıl';

  @override
  String get classNow => 'Şu an derstesin';

  @override
  String get classNext => 'Sıradaki ders';

  @override
  String get classTomorrow => 'Yarın';

  @override
  String minutesLeft(String time) {
    return '$time kaldı';
  }

  @override
  String startsIn(String time) {
    return '$time sonra';
  }

  @override
  String durationHM(int h, int m) {
    return '$h sa $m dk';
  }

  @override
  String durationM(int m) {
    return '$m dk';
  }

  @override
  String riskOneLeft(String course) {
    return '$course: 1 devamsızlık hakkın kaldı';
  }

  @override
  String riskExhausted(String course) {
    return '$course: devamsızlık hakkın bitti';
  }

  @override
  String riskOver(String course, int n) {
    return '$course: devamsızlık sınırını $n aştın';
  }

  @override
  String get riskHint => 'Kalan derslere katılmaya özen göster.';

  @override
  String get attendanceSummaryTitle => 'Devam özeti';

  @override
  String get overallAttendance => 'Genel katılım';

  @override
  String sessionsCount(int n) {
    return '$n oturum';
  }

  @override
  String get calendarTitle => 'Takvim';

  @override
  String get calendarMixed => 'Bazılarına katıldın';

  @override
  String get joinWithQr => 'QR ile katıl';

  @override
  String get joinQrTitle => 'Derse katılım QR\'ı';

  @override
  String get joinQrHint =>
      'Öğrenciler uygulamada Ders Ekle → QR ile katıl\'a dokunup bu kodu okutarak bu şubeye katılır.';

  @override
  String get scanJoinTitle => 'Katılım QR\'ını okut';

  @override
  String get joinQrInvalid => 'Bu bir derse katılım QR\'ı değil.';

  @override
  String get joinQrNotFound => 'Bu QR\'daki şube artık açık değil.';

  @override
  String get joinQrInAttendance =>
      'Bu bir derse katılım QR\'ı. Derse katılmak için Ders Ekle → QR ile katıl\'ı kullan.';

  @override
  String get notificationsTitle => 'Bildirimler';

  @override
  String get notificationsEmpty => 'Henüz bildirim yok.';

  @override
  String get notificationsHint =>
      'Yoklama başlangıçları, devamsızlık uyarıları ve talep sonuçları burada listelenir.';

  @override
  String get forgotPassword => 'Şifremi unuttum';

  @override
  String get forgotPasswordTitle => 'Şifreni mi unuttun?';

  @override
  String get forgotPasswordBody =>
      'Şifreni dersinin öğretmeni ya da sistem yöneticisi sıfırlayabilir; senin için geçici bir şifre oluşturur. Giriş yaptıktan sonra Profil → Şifre değiştir\'den kendi şifreni belirle.\n\nÖğretmensen sistem yöneticisine başvur.';

  @override
  String get notificationsSection => 'Bildirimler';

  @override
  String get remindersTitle => 'Ders hatırlatıcısı';

  @override
  String get remindersSubtitle => 'Ders başlamadan 10 dakika önce bildirim gönder';

  @override
  String get remindersDenied => 'Bildirim izni verilmedi. Telefonun ayarlarından açabilirsin.';

  @override
  String reminderTitle(String course) {
    return '$course 10 dakika sonra başlıyor';
  }

  @override
  String reminderBody(String time, String place) {
    return '$time · $place';
  }

  @override
  String get errorOtherSection =>
      'Bu derste başka bir şubeye kayıtlısın. Kendi şubenin yoklamasına katıl.';

  @override
  String scanEnrolledSuccess(String course) {
    return '$course dersine kaydoldun ve yoklaman alındı';
  }

  @override
  String scanBackfilledAbsences(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Önceki $n oturum devamsızlık olarak yazıldı',
    );
    return '$_temp0';
  }

  @override
  String get qrAutoEnrollLabel => 'QR ile otomatik kayıt';

  @override
  String get qrAutoEnrollHelper =>
      'Kayıtlı olmayan öğrenci yoklama QR\'ını okutunca derse kaydedilir; önceki oturumlar devamsızlık sayılır.';

  @override
  String get qrAutoEnrollOn => 'QR ile otomatik kayıt: açık';

  @override
  String get qrAutoEnrollOff => 'QR ile otomatik kayıt: kapalı';
}
