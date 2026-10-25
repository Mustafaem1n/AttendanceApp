/// Derse katılım QR'ı: öğretmen şube sayfasında gösterir, öğrenci okutup o şubeye katılır.
///
///     YKLJ1|{section_id}|{course_code}
///
/// Gizli bilgi taşımaz: derse katılım zaten herkese açık (ders kodu ile arama), QR yalnızca
/// doğru dersi ve şubeyi bulmayı kolaylaştırır. Yoklama QR'ından (YKL1|…) farklıdır.
abstract final class JoinCode {
  static const prefix = 'YKLJ1';

  static String build(int sectionId, String courseCode) => '$prefix|$sectionId|$courseCode';

  static bool looksLikeJoin(String raw) => raw.startsWith('$prefix|');

  /// Geçersizse `null`.
  static ({int sectionId, String courseCode})? parse(String raw) {
    final parts = raw.trim().split('|');
    if (parts.length != 3 || parts[0] != prefix) return null;
    final id = int.tryParse(parts[1]);
    final code = parts[2].trim().toUpperCase();
    if (id == null || id <= 0 || code.length < 2) return null;
    return (sectionId: id, courseCode: code);
  }
}
