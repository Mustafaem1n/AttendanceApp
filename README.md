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

## Kod kalitesi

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

Super admin, `POST /api/v1/super/teachers` ile öğretmen hesaplarını oluşturur. Öğrenciler uygulamadan kayıt olur.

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
