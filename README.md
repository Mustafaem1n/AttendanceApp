# Yoklama

QR tabanlı üniversite yoklama uygulaması. Öğretmen 10 saniyede bir yenilenen QR ile yoklama alır, öğrenci tek cihaza kilitli hesabıyla QR okutarak katılır. Ayrıntılı gereksinimler ve yol haritası: [PLAN.md](PLAN.md).

| Klasör | İçerik |
|---|---|
| [`backend/`](backend) | Python 3.12 · FastAPI · SQLAlchemy (async) · Alembic · PostgreSQL 16 |
| [`app/`](app) | Flutter (Android, iOS, Web admin paneli) · Riverpod · go_router · dio |

## Gereksinimler

- [uv](https://docs.astral.sh/uv/) (Python 3.12'yi kendisi kurar)
- Flutter 3.41+
- Docker + Docker Compose (veritabanı için)

## Hızlı başlangıç

```bash
cp .env.example .env

# Veritabanı + API (Docker)
docker compose up -d --build
curl http://localhost:8000/api/v1/health

# veya API'yi yerelde çalıştır (yalnızca db Docker'da)
docker compose up -d db
cd backend
uv sync
uv run alembic upgrade head
uv run uvicorn app.main:app --reload
```

API dokümanı: http://localhost:8000/docs

### Flutter

```bash
cd app
flutter pub get
flutter run                                   # bağlı cihaz / emülatör
flutter run -d chrome --web-port 8080         # admin web paneli
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/v1   # gerçek cihazdan yerel API
```

## Testler ve kod kalitesi

Her push ve PR'da [GitHub Actions](.github/workflows/ci.yml) aşağıdakilerin tamamını çalıştırır; ayrıca Docker imajlarını derler, Caddyfile ve compose dosyalarını doğrular.

```bash
# backend
cd backend
uv run ruff check . && uv run ruff format --check .
uv run mypy app tests
uv run pytest          # PATH'te PostgreSQL varsa geçici küme açar; yoksa TEST_DATABASE_URL verin
uv run pytest --cov    # kapsam raporu

# app
cd app
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

## İlk kurulum

```bash
cd backend
uv run python -m app.cli create-superadmin --email admin@uni.edu.tr --first-name Ad --last-name Soyad
```

Super admin, web panelinden (veya `POST /api/v1/super/teachers`) öğretmen hesaplarını oluşturur. Öğrenciler uygulamadan kayıt olur.

### Şifre sıfırlama ve hesap yönetimi

E-posta altyapısı olmadığından şifreler uygulama içinden sıfırlanır: sunucu geçici bir şifre üretir, yalnızca bir kez gösterilir ve kullanıcının tüm oturumları kapanır (cihaz bağlantısı değişmez). Kullanıcı giriş yaptıktan sonra Profil'den kendi şifresini belirler.

- **Öğretmen:** Ders → şube → Öğrenciler → ⋮ → *Şifreyi sıfırla* (yalnızca aktif dönemde dersine kayıtlı öğrenciler).
- **Super admin:** Ana sayfa → *Kullanıcılar*: ad, e-posta veya öğrenci no ile arama; herkesin şifresini sıfırlama; hesabı **devre dışı bırakma / yeniden etkinleştirme** (devre dışı hesap giriş yapamaz, oturumları kapanır, bildirim almaz; ders ve yoklama geçmişi korunur).
- **Öğrenci silme (yalnızca super admin):** Kullanıcılar → öğrenci → ⋮ → *Öğrenciyi sil*. Öğrenci ve tüm verisi (yoklama kayıtları, ders kayıtları, cihazlar, talepler) kalıcı olarak silinir, geri alınamaz. Öğrenci verisi silinmediği sürece saklanır. Öğretmen hesapları silinmez, devre dışı bırakılır.
- Kendi hesabı için herkes Profil'i kullanır.

### Demo verisi

```bash
uv run python -m app.cli seed-demo --students 30
```

Aktif dönem yoksa açar; `ogretmen@demo.edu.tr` öğretmeni, haftanın her günü 08:00–22:00 arası programlı `DEMO101` dersi ve ona kayıtlı `ogrenci001@demo.edu.tr …` (öğrenci no `DEMO0001 …`) öğrencilerini oluşturur. Şifre: `demo1234` (`--password` ile değiştirilebilir). Tekrar çalıştırılabilir; üretim ortamında (`ENVIRONMENT=production`) `--force` olmadan çalışmaz.

Öne çıkan testler: `tests/test_e2e.py` (kayıt → derse katılma → yoklama → okutma → kapatma → export, yalnızca HTTP üzerinden), `tests/test_security.py` (her uç için kimlik doğrulama, rol ve sahiplik sınırları, rate limit, girdi doğrulaması).

### Yük testi (300 eşzamanlı okutma)

```bash
cd backend
uv run python -m app.cli seed-demo --students 300
uv run uvicorn app.main:app --port 8000          # ayrı terminalde
uv run --group load locust -f loadtest/locustfile.py --host http://localhost:8000 \
    --headless --users 300 --spawn-rate 300 --run-time 60s
```

Betik demo öğretmeni adına yoklama açar; 300 öğrenci giriş yapar ve QR'ı aynı anda okutur. Referans ölçüm (Apple M4, tek uvicorn süreci, yerel PostgreSQL 17): 300/300 okutma başarılı, medyan 560 ms, en yavaş 914 ms. Girişler (Argon2, cihaz başına bir kez) aynı anda 300 kişide medyan ~8 sn sürer.

## Migration

```bash
cd backend
uv run alembic revision --autogenerate -m "açıklama"
uv run alembic upgrade head
```

## Push bildirimlerini etkinleştirme

Firebase yapılandırılana kadar bildirimler kapalıdır: uygulama ve sunucu normal çalışır, gönderilmeyen bildirimler `notifications_log` tablosuna `skipped` olarak yazılır.

1. **Firebase projesi** oluştur (console.firebase.google.com) ve Android (`com.yoklama.yoklama`) ile iOS uygulamalarını ekle.
2. **Uygulama yapılandırması** — `app/` içinde:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure      # lib/firebase_options.dart dosyasının yerine gerçeğini yazar
   ```
3. **iOS (APNs):** Apple Developer hesabında bir APNs anahtarı (.p8) oluşturup Firebase → Proje ayarları → Cloud Messaging'e yükle. Xcode'da Runner hedefine **Push Notifications** yeteneğini ekle (Background Modes → Remote notifications zaten açık).
4. **Sunucu:** Firebase → Proje ayarları → Hizmet hesapları → yeni özel anahtar (JSON) indir; dosyayı git dışında tut ve yolunu `.env` dosyasına yaz:
   ```bash
   FIREBASE_CREDENTIALS=/guvenli/yol/firebase-servis-hesabi.json
   ```

Gönderilen bildirimler (PLAN.md §3.11): yoklama başladı (şubedeki öğrenciler), devamsızlık hakkı 1 kaldı / sınır aşıldı, cihaz talebi geldi (öğretmen veya super admin), talep onaylandı/reddedildi (öğrenci). Bildirim metni, cihazın uygulama diline (TR/EN) göre gönderilir.

## Üretime dağıtım

Tek sunucu, Docker Compose: PostgreSQL + API + Caddy (otomatik HTTPS, Flutter Web admin paneli). Dışarıya yalnızca 80/443 açılır.

1. Alan adının DNS kaydını sunucuya yönlendir; 80 ve 443 portlarını aç.
2. Ortam dosyası:
   ```bash
   cp .env.example .env
   ```
   `.env` içinde: `ENVIRONMENT=production`, güçlü `JWT_SECRET` (`python -c "import secrets; print(secrets.token_urlsafe(48))"`), güçlü `POSTGRES_PASSWORD`, `DOMAIN`, `ACME_EMAIL`. Push için `FIREBASE_CREDENTIALS_FILE` (servis hesabı JSON'unun sunucudaki yolu).
3. Başlat:
   ```bash
   docker compose -f docker-compose.prod.yml up -d --build
   docker compose -f docker-compose.prod.yml exec api python -m app.cli create-superadmin \
       --email admin@universite.edu.tr --first-name Ad --last-name Soyad
   ```
4. Web paneli: `https://DOMAIN` · API: `https://DOMAIN/api/v1` · Mobil uygulama bu adresle derlenir:
   `--dart-define=API_BASE_URL=https://DOMAIN/api/v1`.

### Yedekleme

`backup` servisi her gün saat `BACKUP_HOUR`'dan (varsayılan 03:00, İstanbul) sonra veritabanını `./backups/yoklama-YYYYmmdd-HHMMSS.dump` olarak yedekler (`pg_dump` özel biçim) ve `BACKUP_KEEP_DAYS` günden (varsayılan 14) eski yedekleri siler.

- **Elle yedek:** `docker compose -f docker-compose.prod.yml run --rm -e BACKUP_ONCE=1 backup`
- **Sunucu dışına kopya (şart):** yedekler aynı diskte durdukça sunucu kaybında işe yaramaz. Örnek (sunucuda `crontab -e`):
  ```cron
  30 4 * * * rsync -a --delete /srv/yoklama/backups/ yedek@baska-sunucu:/yedekler/yoklama/
  ```
  (veya `rclone sync` ile bir nesne depolamaya).
- **Geri yükleme** (mevcut tablolar yedektekiyle değiştirilir):
  ```bash
  docker compose -f docker-compose.prod.yml stop api
  docker compose -f docker-compose.prod.yml run --rm --entrypoint /restore.sh backup /backups/yoklama-YYYYmmdd-HHMMSS.dump
  docker compose -f docker-compose.prod.yml start api
  ```
- **Geri yükleme denemesi:** ayda bir, yedeği ayrı bir makinede/veritabanında geri yükleyip açılıp açılmadığını kontrol edin; denenmemiş yedek, yedek sayılmaz.

### Veritabanı bakımı

API her gün kendiliğinden temizlik yapar: süresi dolan oturum token'larını ve `LOG_RETENTION_DAYS` (varsayılan 400) günden eski okutma denemesi ile bildirim kayıtlarını siler. Yoklama kayıtları, düzeltme geçmişi ve cihaz geçmişi silinmez.

Notlar:
- Migration'lar API konteyneri her başladığında uygulanır (`alembic upgrade head`).
- Üretimde `/docs` ve `/openapi.json` kapalıdır.
- [Caddyfile](Caddyfile): güvenlik başlıkları, 1 MB istek sınırı, erişim günlüğünde WebSocket token'ı (`?token=`) ve `Authorization` başlığı gizlenir.
- API **tek süreç** çalışır: canlı yoklama akışı ve rate limit süreç belleğindedir. Birden fazla worker/sunucu gerekirse önce Redis'e taşınmalıdır.
- Güncelleme: `git pull && docker compose -f docker-compose.prod.yml up -d --build`.

## Mobil sürüm derleme

### Android

1. Yükleme anahtarı oluştur ve `app/android/key.properties` dosyasını [örneğinden](app/android/key.properties.example) doldur (ikisi de git dışında; anahtarı ve şifreleri yedekle, kaybedilirse Play Store'da güncelleme yapılamaz).
2. Derle:
   ```bash
   cd app
   flutter build appbundle --release --dart-define=API_BASE_URL=https://DOMAIN/api/v1
   # build/app/outputs/bundle/release/app-release.aab → Google Play Console
   ```
   `key.properties` yoksa derleme debug anahtarıyla imzalanır (yalnızca deneme içindir).
3. Android Gradle, JDK 17 veya 21 ister (JDK 25 desteklenmiyor). Birden fazla JDK varsa:
   `flutter config --jdk-dir /Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home`.

### iOS

1. Apple Developer hesabı gerekir. Xcode'da `app/ios/Runner.xcworkspace` → Runner → *Signing & Capabilities*: Team seç, Bundle Identifier'ı hesabına göre ayarla, **Push Notifications** yeteneğini ekle.
2. Derle ve yükle:
   ```bash
   cd app
   flutter build ipa --release --dart-define=API_BASE_URL=https://DOMAIN/api/v1
   # build/ios/ipa/*.ipa → Transporter veya Xcode Organizer ile App Store Connect
   ```
