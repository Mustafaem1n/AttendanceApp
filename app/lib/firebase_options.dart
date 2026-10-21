// YER TUTUCU: Firebase projesi oluşturulunca `flutterfire configure` bu dosyanın üzerine
// gerçek yapılandırmayı yazar (README → "Push bildirimlerini etkinleştirme").
// O zamana kadar push bildirimleri kapalıdır; uygulamanın geri kalanı normal çalışır.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform =>
      throw UnsupportedError('Firebase yapılandırılmadı: `flutterfire configure` çalıştırın.');
}
