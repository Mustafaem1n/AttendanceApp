# 📋 Yoklama — QR Tabanlı Üniversite Yoklama Uygulaması

> **Durum:** Faz 0–8 tamamlandı (Firebase, mağaza imzalama ve sunucu kurulumu kullanıcı hesaplarıyla yapılacak)
> **Son güncelleme:** 2026-10-22
> **İşaretleme:** `- [ ]` yapılmadı · `- [x]` tamamlandı · `- [~]` devam ediyor / kısmen

---

## 1. Proje Özeti

Öğretmenlerin (Admin) ders açıp, ders saatinde tek tuşla **5 saniyede bir yenilenen QR kod** ile yoklama aldığı; öğrencilerin (User) uygulama içinden kamerayı açıp QR okutarak derse katıldığı bir mobil + web uygulaması.

**Ana güvenlik fikri:** Bir öğrenci hesabı **yalnızca tek bir cihaza** bağlıdır; bir cihaz da yalnızca tek bir öğrenci hesabına bağlıdır. Cihaz değişikliği yalnızca dersin öğretmeninin onayıyla yapılır. QR'ın 5 saniyede bir değişmesi fotoğrafla paylaşımı engeller.

### Teknoloji kararı
| Katman | Teknoloji | Neden |
|---|---|---|
| Mobil (Android + iOS) | **Flutter 3.x (Dart)** | Tek kod tabanı, native kamera/bildirim/haptik erişimi, akıcı animasyonlar |
| Admin Web Paneli | **Flutter Web** (aynı proje) | Ekstra kod tabanı yok; rol bazlı, geniş ekran layout'u |
| Backend | **Python 3.12 + FastAPI** | Async, WebSocket desteği yerleşik, otomatik OpenAPI dokümanı |
| Veritabanı | **PostgreSQL 16** | İlişkisel veri, unique constraint'lerle cihaz kilidinin DB seviyesinde garantisi |
| Bildirim | **Firebase Cloud Messaging (FCM)** | Android + iOS push için standart |
| Dağıtım | **Docker Compose + Caddy (otomatik HTTPS)** | Tek komutla ayağa kalkar |

> ✅ Flutter bu proje için iyi bir seçim: mobil + web paneli tek kodla çıkıyor, `mobile_scanner` ile hızlı QR okuma, `AnimatedSwitcher` ile yumuşak QR geçişi doğal olarak destekleniyor. Vue 3'e geri dönmeye gerek yok.

---

## 2. Kullanıcı Rolleri

| Rol | Açıklama | Cihaz kuralı |
|---|---|---|
| **Super Admin** | Sistemi kuran kişi. Öğretmen (Admin) hesaplarını oluşturur, dönemleri yönetir. İlk kurulumda CLI komutu ile oluşturulur. | Serbest |
| **Admin (Öğretmen)** | Ders/şube açar, yoklama alır, devamsızlıkları görür/düzenler, export alır, cihaz değişikliği taleplerini onaylar. | **Serbest** (birden fazla cihaz + web) |
| **User (Öğrenci)** | Kayıt olur, derse katılır, yoklamaya katılır, kendi devamsızlığını görür. | **Tek cihaz, kilitli** |

---

## 3. Fonksiyonel Gereksinimler

### 3.1 Kayıt & Giriş
- **FR-01** Öğrenci kaydı: **Ad, Soyad, Öğrenci No, Öğrenci E-postası, Şifre** (hepsi zorunlu).
  - Öğrenci No ve E-posta sistemde benzersiz olmalı.
- **FR-02** Giriş: **E-posta veya Öğrenci No + Şifre** → JWT (access + refresh token).
- **FR-03** Admin hesapları Super Admin tarafından oluşturulur (öğretmen kendi kendine kayıt olamaz).
- **FR-04** Şifre en az 8 karakter; Argon2 ile hash'lenir.

### 3.2 Cihaz Kilidi (Kritik)
- **FR-10** Öğrenci **ilk girişte** cihazına **otomatik bağlanır**.
- **FR-11** Bağlı cihaz dışında herhangi bir cihazdan giriş → **reddedilir** (`DEVICE_MISMATCH`), "Cihaz değişikliği talebi gönder" ekranı açılır.
- **FR-12** Bir cihaza bağlı hesap varken o cihazdan **başka bir öğrenci hesabıyla giriş → reddedilir** (`DEVICE_TAKEN`). Çıkış yapmak cihazı serbest bırakmaz.
- **FR-13** Uygulama silinip yeniden yüklenirse → **yeni cihaz sayılır** → admin onayı gerekir.
- **FR-14** Cihaz değişikliği talebi: öğrenci **kısa bir açıklama mesajı** yazar; talep **öğrencinin kayıtlı olduğu derslerin öğretmenlerine** gider. Herhangi bir öğretmen onaylayabilir; ilk karar geçerlidir. (Hiç dersi yoksa → Super Admin'e gider.)
- **FR-15** Onay sonrası: eski cihaz bağlantısı kaldırılır, eski cihazdaki tüm oturumlar **anında geçersiz** olur, yeni cihaz bağlanır, öğrenciye bildirim gider.
- **FR-16** Admin bir öğrencinin cihaz geçmişini görebilir.
- **FR-17** *(2026-10-21 eki)* Öğrenci, giriş yaptığı **mevcut cihazından** Profil → "Cihaz değişikliği talebi" ile sebebini yazarak izin ister; talebe **yalnızca super admin karar verir** (onay/ret); dersin öğretmeni talebi Talepler'de görür ama karar veremez (`SUPER_ADMIN_ONLY`; push bildirimi Faz 7). Super admin onaylarsa öğrenciye **tek seferlik başka cihazdan giriş izni** tanımlanır. İzin, öğrenci **eski cihazından çıkış yaptıktan sonra** yeni cihazdaki ilk girişte kullanılır (eski cihaz pasiflenir, eski token'lar geçersiz olur); çıkış yapmadan denerse `LOGOUT_REQUIRED`. Aynı anda tek cihaz kuralı korunur. Telefon kaybı gibi durumlar için FR-11'deki yeni cihazdan talep akışı sürer.
- **FR-18** *(2026-10-21 eki)* Öğrenci ve öğretmen Profil'den e-postasını ve şifresini değiştirebilir (mevcut şifre ile). Şifre değişince diğer cihazlardaki oturumlar kapanır.

### 3.3 Ders & Şube Yönetimi (Admin)
- **FR-20** Dönem yönetimi (örn. "2026-2027 Güz"). Aktif dönem tek tanedir; eski dönemler arşivde görüntülenir.
- **FR-21** **Ders Ekle** formu:
  - Ders Adı *(zorunlu)*
  - Ders Kodu *(zorunlu, örn. MAT101)*
  - Şube *(opsiyonel, örn. 1, 2, 3)*
  - Derslik *(opsiyonel, örn. B-204)*
  - Gün + Başlangıç saati + Bitiş saati *(en az 1 adet zorunlu)*
  - Sağdaki **➕** butonu ile ikinci/üçüncü gün-saat satırı eklenir, **➖** ile silinir
  - Devamsızlık hakkı *(opsiyonel, sayı — "kaç kez gelmeyebilirler?"; boş bırakılırsa sınır yok)*
- **FR-22** Aynı öğretmenin aynı koddaki farklı şubeleri tek ders altında gruplanır:
  ```
  MAT101 – Matematik I
   ├─ Şube 1 → Salı 09:40–12:30
   ├─ Şube 2 → Çarşamba 13:40–16:30
   └─ Şube 3 → Pazartesi 09:40–11:30, Perşembe 13:40–15:30
  ```
- **FR-23** Saat çakışması kontrolü: aynı öğretmenin aynı gün-saatte iki dersi olamaz (uyarı verir).
- **FR-24** Ders/şube düzenleme ve silme (yoklama kaydı olan şube silinemez, sadece arşivlenir).

### 3.4 Derse Katılma (Öğrenci)
- **FR-30** Başlangıçta öğrenci hiçbir ders görmez.
- **FR-31** **Ders Ekle** → ders kodunu yazar (örn. `MAT101`) → aktif dönemde bu kodla açılmış tüm dersler/şubeler listelenir (Ders adı, öğretmen, şube, gün-saat).
- **FR-32** İstediği şubeye dokunur → onay → dahil olur. Aynı derste yalnızca **bir şubeye** kayıtlı olabilir.
- **FR-33** Öğrenci dersten ayrılabilir (sadece o dönem içinde, yoklama kaydı korunur).

### 3.5 Ana Ekran & Ders Programı
- **FR-40** Admin ana ekranı: haftalık ders programı (ders adı, kodu, şube, gün, saat, derslik) + büyük **"Yoklama Al"** butonu.
- **FR-41** Öğrenci ana ekranı: kendi ders programı + **"Yoklamaya Katıl"** butonu (sadece kayıtlı olduğu bir şubede açık yoklama varken **aktif**).
- **FR-42** Görünüm: **Geniş ekran (web/tablet) → haftalık ızgara**, **Telefon → gün gün liste** (sekmeli: Pzt, Sal, …; bugün seçili açılır).
- **FR-43** Ders detayı (Admin): kayıtlı öğrenci listesi, şube bazında filtre, her öğrencinin devamsızlık sayısı.

### 3.6 Yoklama Alma (Admin)
- **FR-50** **"Yoklama Al"** butonuna basınca sistem, öğretmenin **şu anki gün/saatine göre** hangi şubenin dersinde olduğunu otomatik bulur.
  - Eşleşme penceresi: ders başlangıcından **15 dk önce** → ders bitişi.
  - Eşleşme yoksa veya birden fazlaysa → öğretmene şube seçim listesi gösterilir.
- **FR-51** Başlatmadan önce **"Yoklama kaç dakika açık kalsın?"** sorulur (hazır seçenekler: 5 / 10 / 15 / 20 dk + özel). Süre bitince **otomatik kapanır**.
- **FR-52** Öğretmen yoklamayı **istediği an elle kapatabilir**.
- **FR-53** QR ekranı:
  - QR kod **5 saniyede bir** yenilenir (2026-10-24'te 10 sn'den indirildi).
  - Geçiş **yumuşak** (crossfade + hafif scale animasyonu, ~400 ms).
  - QR etrafında 5 saniyelik **dairesel geri sayım halkası**.
  - Canlı sayaç: **"22 / 40 katıldı"** (WebSocket ile anlık).
  - Kalan süre göstergesi (örn. "07:32 kaldı").
  - Katılan öğrencilerin canlı listesi (yana kaydırılabilir panel).
  - **Tam ekran / projeksiyon modu** (web panelinde).
- **FR-54** Aynı şube için aynı anda yalnızca bir açık yoklama olabilir.
- **FR-55** Yoklama başladığında şubedeki öğrencilere push bildirimi: **"MAT101 yoklaması başladı"**.

### 3.7 Yoklamaya Katılma (Öğrenci)
- **FR-60** **"Yoklamaya Katıl"** → uygulama içinden **kamera açılır** (ML Kit tabanlı tarayıcı).
- **FR-61** QR okununca sunucuya gönderilir; kontroller sırasıyla:
  1. JWT geçerli mi?
  2. İstek, hesaba **bağlı cihazdan** mı geliyor?
  3. QR imzası geçerli mi ve **süresi dolmamış** mı? (mevcut periyot + 1 sn tolerans)
  4. Yoklama oturumu **açık** mı?
  5. Öğrenci bu oturumun **şubesine kayıtlı** mı?
  6. Daha önce bu oturumda katılmış mı? (tekrar → "Zaten katıldınız")
- **FR-62** Başarılı → **titreşim + başarı sesi + yeşil tik animasyonu**, "MAT101 – Şube 1 yoklamasına katıldınız".
- **FR-63** Başarısız → **kırmızı animasyon + hata titreşimi + sebep** (örn. "QR kodunun süresi doldu, tekrar okutun", "Bu derse kayıtlı değilsiniz", "Yetkisiz cihaz").
- **FR-64** **Ana ekran kısayolu:** Uygulama simgesine uzun basınca **"Yoklamaya Katıl"** → direkt kamerayı açar.

### 3.8 Devam Kaydı & Düzenleme
- **FR-70** Durumlar: **Geldi / Gelmedi**.
- **FR-71** Yoklama kapandığında QR okutmayan tüm kayıtlı öğrenciler otomatik **Gelmedi** olarak işaretlenir.
- **FR-72** Öğretmen herhangi bir oturumda bir öğrencinin durumunu **elle değiştirebilir**; her değişiklik **audit log**'a yazılır (kim, ne zaman, eski → yeni).

### 3.9 Devamsızlık Takibi
- **FR-80** Devamsızlık **kümülatif** sayılır: öğretmen her yoklama açtığında o oturum 1 sayılır, gelmeyenin devamsızlığı 1 artar (önceden planlanan oturum hesabı yoktur). Ders oluşturulurken opsiyonel **devamsızlık hakkı** (sayı) girilirse kalan hak `hak − devamsızlık` olarak düşer; girilmezse sınır yoktur, devamsızlıklar yine sayılır. Hak sonradan eklenebilir/değiştirilebilir/kaldırılabilir. *(2026-10-21 değişikliği: yüzdelik sınır ve planlanan oturum hesabı kaldırıldı.)*
- **FR-81** Renkli ilerleme barları (öğrenci ve admin ekranlarında):
  - 🟢 **Yeşil:** sınırın < %50'si
  - 🟡 **Sarı:** sınırın %50 – %99'u
  - 🔴 **Kırmızı:** sınıra ulaşıldı / aşıldı
- **FR-82** Bildirim (yalnızca devamsızlık hakkı tanımlı derslerde): **"MAT101 devamsızlık sınırına 1 hakkın kaldı"** ve sınır aşıldığında ayrıca bildirim.
- **FR-83** Öğrenci kendi derslerinde: toplam oturum, geldiği, gelmediği, kalan hakkı ve oturum bazlı geçmişi görür.

### 3.10 Export
- **FR-90** Kapsam: **ders bazında (tüm şubeler)** veya **şube bazında**.
- **FR-91** **Tarih aralığı filtresi** (başlangıç – bitiş).
- **FR-92** Format: **CSV** ve **XLSX**.
- **FR-93** Yapı: **matris**
  ```
  Öğrenci No;Ad Soyad;Şube;01.10.2026;08.10.2026;15.10.2026;Geldi;Gelmedi;Devamsızlık %
  2021001;Ali Yılmaz;1;+;+;-;2;1;33
  ```
  (`+` = Geldi, `-` = Gelmedi; XLSX'te hücreler yeşil/kırmızı renklendirilir)
- **FR-94** CSV: **UTF-8 BOM + `;` ayraç** (Excel'de Türkçe karakter sorunsuz).
- **FR-95** Mobilde: dosya paylaşım menüsü açılır. Web'de: doğrudan indirme.

### 3.11 Bildirimler
| Olay | Alıcı | Metin (TR) |
|---|---|---|
| Yoklama başladı | Şubedeki öğrenciler | "MAT101 yoklaması başladı" |
| Devamsızlık sınırına 1 kaldı | Öğrenci | "MAT101 devamsızlık sınırına 1 hakkın kaldı" |
| Devamsızlık sınırı aşıldı | Öğrenci | "MAT101 devamsızlık sınırını aştın" |
| Cihaz değişikliği talebi geldi | Dersin öğretmen(ler)i | "Ali Yılmaz cihaz değişikliği talep etti" |
| Cihaz değişikliği onaylandı/reddedildi | Öğrenci (yeni cihaz) | "Cihaz değişikliği talebin onaylandı" |

### 3.12 Genel
- **FR-100** Dil: **Türkçe + İngilizce** (cihaz diline göre otomatik, ayarlardan değiştirilebilir).
- **FR-101** **Dark mode** (sistem / açık / koyu).
- **FR-102** Saat dilimi: `Europe/Istanbul` (sunucu UTC saklar, istemci yerelde gösterir).

---

## 4. Fonksiyonel Olmayan Gereksinimler

| ID | Gereksinim |
|---|---|
| NFR-01 | QR okutma → sunucu cevabı **< 500 ms** (p95) |
| NFR-02 | QR tarayıcı açılış süresi **< 1 sn** |
| NFR-03 | Tek ders oturumunda **300 öğrencinin** eşzamanlı okutmasını kaldırmalı |
| NFR-04 | Tüm trafik **HTTPS/WSS** |
| NFR-05 | Şifreler Argon2id; JWT access 15 dk, refresh 30 gün |
| NFR-06 | Giriş ve QR endpoint'lerinde rate limit (brute-force koruması) |
| NFR-07 | KVKK: öğrenci verileri yalnızca dersin öğretmeni tarafından görülebilir |
| NFR-08 | Backend test kapsamı kritik modüllerde (auth, device, attendance) **≥ %80** |
| NFR-09 | Android 8+ / iOS 14+ desteği |

---

## 5. Sistem Mimarisi

```
┌────────────────────────────┐        ┌────────────────────────────┐
│  Flutter Mobil (iOS/Android)│        │  Flutter Web (Admin Paneli)│
│  • Öğrenci arayüzü          │        │  • Haftalık ızgara         │
│  • Öğretmen arayüzü         │        │  • Projeksiyon QR modu     │
│  • mobile_scanner (ML Kit)  │        │  • Export / raporlar       │
└──────────────┬─────────────┘        └──────────────┬─────────────┘
               │  HTTPS (REST/JSON)  +  WSS (canlı sayaç)           │
               └───────────────────────┬───────────────────────────┘
                                       ▼
                         ┌───────────────────────────┐
                         │   Caddy (reverse proxy,    │
                         │   otomatik TLS sertifikası)│
                         └─────────────┬─────────────┘
                                       ▼
          ┌────────────────────────────────────────────────────┐
          │                 FastAPI (Python 3.12)               │
          │  ┌──────────┐ ┌──────────┐ ┌───────────┐ ┌────────┐ │
          │  │ auth     │ │ devices  │ │ courses   │ │ export │ │
          │  ├──────────┤ ├──────────┤ ├───────────┤ ├────────┤ │
          │  │attendance│ │ ws (live)│ │ notify    │ │ admin  │ │
          │  └──────────┘ └──────────┘ └───────────┘ └────────┘ │
          │  Arka plan görevi: süresi dolan oturumları kapatma  │
          └───────┬───────────────────────────────┬────────────┘
                  ▼                               ▼
        ┌──────────────────┐            ┌──────────────────────┐
        │  PostgreSQL 16   │            │ Firebase Cloud       │
        │                  │            │ Messaging (push)     │
        └──────────────────┘            └──────────────────────┘
```

### 5.1 QR Token Mekanizması (TOTP benzeri)

Amaç: QR her 5 sn değişsin, ağ gecikmesi geçişi bozmasın, fotoğrafla paylaşım işe yaramasın.

1. Öğretmen yoklamayı başlatır → sunucu oturum için rastgele **`session_secret`** (32 byte) üretir ve **yalnızca öğretmen istemcisine** döner.
2. Öğretmen cihazı QR içeriğini **yerelde** hesaplar (ağa bağımlı olmadan, tam zamanında, yumuşak geçiş):
   ```
   period  = floor(unix_time / 5)
   sig     = HMAC_SHA256(session_secret, f"{session_id}:{period}")[:16]
   QR      = "YKL1|{session_id}|{period}|{base64url(sig)}"
   ```
3. Öğrenci QR'ı okuyunca payload sunucuya gider; sunucu aynı HMAC'i hesaplar ve şunu kabul eder:
   - `period == current_period`, **veya**
   - `period == current_period - 1` **ve** yeni periyodun ilk 1 saniyesi içindeyiz (geçiş toleransı).
4. Saat sapmasına karşı: oturum başlarken sunucu, öğretmen cihazına `server_time` gönderir; istemci `offset = server_time - local_time` uygular.

### 5.2 Cihaz Kilidi Mekanizması

```
Uygulama ilk kurulumda:
  install_id  = UUIDv4 (rastgele)   → güvenli depolamada saklanır (kurulum başına benzersiz)
  hardware_id = ANDROID_ID (Android) / identifierForVendor (iOS)  → ikincil parmak izi
  (iOS'ta Keychain uninstall sonrası kalabildiği için ilk açılışta "first_run" bayrağı
   kontrol edilip eski Keychain kayıtları silinir → silinip yüklenen uygulama = yeni cihaz)
```

**Giriş akışı (öğrenci):**
```
POST /auth/login {identifier, password, install_id, hardware_id, platform, model}
 │
 ├─ Şifre yanlış ─────────────────────────────► 401 INVALID_CREDENTIALS
 │
 ├─ Hesabın aktif cihazı YOK (ilk giriş)
 │    ├─ install_id veya hardware_id başka hesabın aktif cihazında ─► 403 DEVICE_TAKEN
 │    └─ Değilse → cihazı bağla ───────────────► 200 tokens
 │
 ├─ Hesabın aktif cihazı == install_id ─────────► 200 tokens
 │
 └─ Hesabın aktif cihazı != install_id ─────────► 403 DEVICE_MISMATCH
                                                   + kısa ömürlü "device_request_token"
                                                   (sadece talep göndermeye yetkili)
```

**Her korumalı istekte:** JWT içinde `device_id` + `token_version` bulunur; `X-Install-Id` header'ı ile birlikte kontrol edilir. Cihaz değişikliği onaylanınca kullanıcının `token_version` değeri artırılır → eski cihazdaki tüm token'lar anında geçersiz.

**Veritabanı garantisi:** `devices` tablosunda `UNIQUE(user_id) WHERE is_active` ve `UNIQUE(install_id) WHERE is_active` partial index'leri → yarış durumunda bile iki aktif bağlantı oluşamaz.

### 5.3 Yoklama Oturumu Yaşam Döngüsü
```
[Yoklama Al] → otomatik şube tespiti → süre seçimi → OPEN
      │                                              │
      │   WS: her katılımda {present, total, öğrenci} │
      ▼                                              ▼
 Öğretmen "Bitir"  ── veya ──  ends_at geçti (arka plan görevi, 15 sn'de bir)
      │
      ▼
   CLOSED → katılmayanlar "Gelmedi" yazılır → devamsızlık eşik kontrolü → bildirimler
```

---

## 6. Veritabanı Şeması

```sql
users            (id, role[super_admin|admin|student], first_name, last_name,
                  student_no UNIQUE NULL, email UNIQUE, password_hash,
                  locale, token_version INT, created_at, is_active)

devices          (id, user_id FK, install_id, hardware_id, platform, model,
                  fcm_token, is_active BOOL, bound_at, revoked_at)
                  -- partial UNIQUE (user_id) WHERE is_active
                  -- partial UNIQUE (install_id) WHERE is_active

device_change_requests
                 (id, user_id FK, new_install_id, new_hardware_id, new_platform,
                  new_model, new_fcm_token, message TEXT(<=300),
                  status[pending|approved|rejected], decided_by FK users NULL,
                  decided_at, created_at)

terms            (id, name, start_date, end_date, is_active)

courses          (id, term_id FK, teacher_id FK, code, name,
                  absence_limit SMALLINT NULL, created_at)   -- NULL = sınır yok
                  -- UNIQUE (term_id, teacher_id, code)

sections         (id, course_id FK, name NULL, classroom NULL, is_archived)
                  -- name NULL = şubesiz ders

schedule_slots   (id, section_id FK, weekday 0-6, start_time, end_time)

enrollments      (id, student_id FK, section_id FK, course_id FK, enrolled_at, left_at NULL)
                  -- partial UNIQUE (student_id, course_id) WHERE left_at IS NULL

attendance_sessions
                 (id, section_id FK, slot_id FK NULL, started_by FK,
                  session_secret BYTEA, started_at, ends_at, closed_at NULL,
                  status[open|closed])
                  -- partial UNIQUE (section_id) WHERE status='open'

attendance_records
                 (id, session_id FK, student_id FK, status[present|absent],
                  source[qr|manual|auto], scanned_at NULL, device_id FK NULL)
                  -- UNIQUE (session_id, student_id)

attendance_audit (id, record_id FK, changed_by FK, old_status, new_status, changed_at)

scan_attempts    (id, session_id, student_id, device_id, result_code, created_at)
                  -- şüpheli deneme analizi için

notifications_log(id, user_id, type, payload JSONB, status[sent|failed|skipped], sent_at)

push_tokens      (id, token UNIQUE  -- FCM FID, user_id FK, device_id FK NULL, platform,
                  locale, updated_at)   -- Faz 7: devices.fcm_token yerine (tüm roller)

refresh_tokens   (jti UUID PK, user_id FK, device_id FK NULL, expires_at, revoked_at,
                  created_at)
                  -- refresh rotasyonu + tek oturumdan çıkış; kullanılmış token tekrar
                  -- gelirse token_version artırılır (tüm oturumlar düşer)

device_change_requests ek: partial UNIQUE (user_id) WHERE status='pending'

-- Bütünlük (CHECK, 2026-10-24): users.email = lower(email); öğrenci ⇔ student_no dolu;
-- users/push_tokens.locale IN ('tr','en'); attendance_sessions.started_at < ends_at.
-- Temizlik indeksleri: refresh_tokens(expires_at), scan_attempts(created_at),
-- notifications_log(sent_at).
```

---

## 7. API Tasarımı (REST, `/api/v1`)

### Auth
| Metot | Yol | Açıklama |
|---|---|---|
| POST | `/auth/register` | Öğrenci kaydı |
| POST | `/auth/login` | Giriş (+ cihaz kontrolü) |
| POST | `/auth/refresh` | Token yenileme |
| POST | `/auth/logout` | Çıkış (cihaz bağlantısı **korunur**) |
| GET | `/auth/me` | Profil |

### Cihaz
| Metot | Yol | Açıklama |
|---|---|---|
| POST | `/devices/change-requests` | Talep oluştur (`device_request_token` ile) |
| GET | `/devices/change-requests/mine` | Öğrencinin talep durumu |
| GET | `/admin/device-requests?status=pending` | Öğretmene gelen talepler |
| POST | `/admin/device-requests/{id}/approve` | Onayla |
| POST | `/admin/device-requests/{id}/reject` | Reddet |
| GET | `/admin/students/{id}/devices` | Cihaz geçmişi |
| PUT | `/devices/fcm-token` | Push token güncelle |

### Dönem / Ders / Şube (Admin)
| Metot | Yol | Açıklama |
|---|---|---|
| GET/POST | `/admin/terms` | Dönem listele/oluştur (super admin) |
| GET/POST | `/admin/courses` | Ders listele / oluştur (şube + slotlarla birlikte) |
| GET/PUT/DELETE | `/admin/courses/{id}` | Detay / güncelle / sil |
| POST | `/admin/courses/{id}/sections` | Şube ekle |
| PUT/DELETE | `/admin/sections/{id}` | Şube güncelle / arşivle |
| GET | `/admin/sections/{id}/students` | Kayıtlı öğrenciler + devamsızlık özeti |
| GET | `/admin/schedule` | Öğretmenin haftalık programı |
| POST | `/super/teachers` | Öğretmen hesabı oluştur |
| GET | `/super/users?q=&role=` | Kullanıcı arama (super admin) |
| PUT | `/super/users/{id}/active` | Hesabı devre dışı bırak / etkinleştir (super admin) |
| DELETE | `/super/users/{id}` | Öğrenciyi ve tüm verisini kalıcı sil (yalnızca super admin, yalnızca öğrenci) |
| POST | `/admin/users/{id}/reset-password` | Geçici şifre üret (öğretmen: kendi öğrencileri, super admin: herkes) |

### Öğrenci
| Metot | Yol | Açıklama |
|---|---|---|
| GET | `/courses/search?code=MAT101` | Aktif dönemde koda göre ders/şube arama |
| POST | `/enrollments` | `{section_id}` ile derse katıl |
| DELETE | `/enrollments/{id}` | Dersten ayrıl |
| GET | `/me/schedule` | Haftalık programım |
| GET | `/me/attendance` | Tüm derslerimde devam özeti (bar verileri) |
| GET | `/me/attendance/{course_id}` | Ders bazlı oturum geçmişi |
| GET | `/me/active-session` | Şu an açık yoklama var mı? (buton aktifliği) |

### Yoklama
| Metot | Yol | Açıklama |
|---|---|---|
| GET | `/admin/sessions/suggest` | Şu anki saate göre şube önerisi |
| POST | `/admin/sessions` | `{section_id, duration_min}` → `session_secret`, `server_time` |
| POST | `/admin/sessions/{id}/close` | Elle kapat |
| GET | `/admin/sessions/{id}` | Oturum detay + katılımcılar |
| GET | `/admin/sections/{id}/sessions` | Şubenin geçmiş oturumları |
| PATCH | `/admin/records/{id}` | Durumu elle değiştir (audit'li) |
| POST | `/attendance/scan` | `{qr_payload}` → öğrenci katılımı |
| WS | `/ws/sessions/{id}` | Canlı sayaç + katılımcı akışı (öğretmen) |

### Export
| Metot | Yol | Açıklama |
|---|---|---|
| GET | `/admin/export?course_id=&section_id=&from=&to=&format=csv\|xlsx` | Matris export |

### Hata Kodları (istemcide TR/EN çevrilir)
`VALIDATION_ERROR`, `UNAUTHORIZED`, `FORBIDDEN`, `TOKEN_EXPIRED`, `TOKEN_INVALID`, `TOKEN_REVOKED`, `EMAIL_TAKEN`, `STUDENT_NO_TAKEN`, `ACCOUNT_DISABLED`, `PLATFORM_NOT_ALLOWED`, `INVALID_CREDENTIALS`, `DEVICE_MISMATCH`, `DEVICE_TAKEN`, `DEVICE_REQUEST_PENDING`, `REQUEST_ALREADY_DECIDED`, `NOT_FOUND`, `QR_EXPIRED`, `QR_INVALID`, `SESSION_CLOSED`, `NOT_ENROLLED`, `ALREADY_MARKED`, `SESSION_ALREADY_OPEN`, `SCHEDULE_CONFLICT`, `NO_ACTIVE_TERM`, `SECTION_NAME_TAKEN`, `COURSE_CODE_TAKEN`, `ALREADY_ENROLLED`, `TERM_CLOSED`, `TERM_NAME_TAKEN`, `SECTION_ARCHIVED`, `RATE_LIMITED`, `CANNOT_MANAGE_SELF`, `ONLY_STUDENTS_DELETABLE`

---

## 8. Ekranlar

### 8.1 Ortak
- Splash → Giriş → (Öğrenci) Kayıt Ol
- **Cihaz Uyuşmazlığı** ekranı → "Cihaz değişikliği talebi gönder" (mesaj kutusu) → "Talebin beklemede" durumu
- Ayarlar: Dil (TR/EN), Tema (Sistem/Açık/Koyu), Profil, Çıkış
- *(2026-10-21)* Öğrenci ve öğretmen için **alt bar**: **Ana sayfa** (büyük yoklama butonu + Derslerim) · **Ders programım** (haftanın tamamı tek seferde: telefonda gün başlıklı tek liste, geniş ekranda ızgara) · **Profil** (hesap bilgisi, e-posta/şifre değiştir, öğrencide "Cihaz değişikliği talebi", öğretmende "Talepler", görünüm, çıkış). Super admin ekranları değişmedi.

### 8.2 Öğrenci (mobil)
| Ekran | İçerik |
|---|---|
| **Ana Sayfa** | Büyük "Yoklamaya Katıl" butonu (açık yoklama yoksa gri + "Şu an açık yoklama yok") + Derslerim kartları; program "Ders programım" sekmesinde |
| **QR Tarayıcı** | Tam ekran kamera, ortada tarama çerçevesi, flaş butonu; sonuç overlay'i (yeşil ✓ / kırmızı ✕ + sebep) |
| **Derslerim** | Her ders için kart: ad, kod, şube, renkli devamsızlık barı, "X/Y hak kaldı" |
| **Ders Detayı** | Oturum oturum geçmiş (tarih, Geldi/Gelmedi), istatistik |
| **Ders Ekle** | Kod arama kutusu → sonuç listesi (öğretmen, şube, gün-saat) → "Katıl" |

### 8.3 Öğretmen (mobil + web)
| Ekran | İçerik |
|---|---|
| **Ana Sayfa** | Büyük "Yoklama Al" butonu + Derslerim kartları; haftalık program "Ders programım" sekmesinde, bekleyen talepler Profil sekmesinde rozet |
| **Yoklama Başlat** | Otomatik tespit edilen ders kartı ("MAT101 – Şube 1, Salı 09:40–12:30") → [Değiştir] → süre seçimi → [Başlat] |
| **QR Ekranı** | Büyük QR, geri sayım halkası, "22/40", kalan süre, canlı liste, [Bitir], (web) [Tam Ekran] |
| **Derslerim** | Ders kartları → şubeler |
| **Ders Ekle/Düzenle** | Form: Ad*, Kod*, Şube, Derslik, devamsızlık hakkı (opsiyonel); gün/saat satırları + ➕ / ➖ |
| **Şube Detayı** | Öğrenci listesi + devamsızlık barları, oturum geçmişi |
| **Oturum Detayı** | Öğrenci bazlı Geldi/Gelmedi, dokunarak değiştirme |
| **Export** | Ders/şube seçimi, tarih aralığı, CSV/XLSX |
| **Cihaz Talepleri** (Profil → Talepler) | Öğrenci, mesajı, talep türü (yeni cihazdan giriş / cihaz değiştirme izni), eski cihaz ↔ yeni cihaz modeli, tarih, [Onayla]/[Reddet] |
| **(Super Admin) Öğretmenler & Dönemler** | Öğretmen hesabı oluştur, dönem yönet |

---

## 9. Kullanılacak Kütüphaneler

### 9.1 Flutter (`app/`)
| Amaç | Paket |
|---|---|
| State management | `flutter_riverpod` |
| Routing (rol bazlı guard) | `go_router` |
| HTTP | `dio` (+ interceptor: token yenileme, `X-Install-Id`) |
| WebSocket | `web_socket_channel` |
| Model/serileştirme | `freezed`, `json_serializable` |
| Güvenli depolama | `flutter_secure_storage` |
| Basit ayarlar | `shared_preferences` |
| Cihaz bilgisi | `device_info_plus`, `android_id` |
| UUID | `uuid` |
| QR üretme | `qr_flutter` |
| QR okuma (ML Kit / Apple Vision) | `mobile_scanner` |
| Kamera izni | `permission_handler` |
| Push bildirim | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` |
| Ana ekran kısayolu | `quick_actions` |
| Haptik | `HapticFeedback` (SDK) + `vibration` |
| Ses | `audioplayers` |
| Animasyon | `lottie` (başarı/hata animasyonları) |
| Grafik | `fl_chart` |
| Çoklu dil | `flutter_localizations`, `intl` (ARB dosyaları) |
| Tarih/saat seçici | SDK `showTimePicker` |
| Dosya paylaşma / kaydetme | `share_plus`, `path_provider` |
| Test | `flutter_test`, `mocktail`, `integration_test` |

**UI:** Material 3, özel renk paleti (marka rengi: koyu mavi/indigo), `ColorScheme.fromSeed` ile açık/koyu tema, `Inter` fontu (`google_fonts`).

### 9.2 Python (`backend/`)
| Amaç | Paket |
|---|---|
| Web framework | `fastapi`, `uvicorn[standard]` |
| ORM | `sqlalchemy[asyncio]` 2.x, `asyncpg` |
| Migration | `alembic` |
| Validasyon / ayarlar | `pydantic` v2, `pydantic-settings` |
| JWT | `pyjwt` |
| Şifre hash | `argon2-cffi` (`pwdlib`) |
| E-posta doğrulama | `email-validator` |
| Rate limit | `slowapi` |
| XLSX | `openpyxl` |
| Push | `firebase-admin` |
| Arka plan görevi | `apscheduler` |
| Test | `pytest`, `pytest-asyncio`, `httpx`, `testcontainers[postgres]` |
| Kod kalitesi | `ruff`, `mypy` |
| Paket yönetimi | `uv` |

### 9.3 Altyapı
- Docker + Docker Compose (`api`, `db`, `caddy`)
- Caddy (otomatik Let's Encrypt HTTPS; Flutter Web build'ini de statik olarak sunar)
- GitHub Actions (lint + test + build)

---

## 10. Klasör Yapısı

```
yoklama/
├── PLAN.md
├── README.md
├── docker-compose.yml
├── Caddyfile
├── .env.example
├── backend/
│   ├── pyproject.toml
│   ├── alembic/
│   ├── app/
│   │   ├── main.py
│   │   ├── core/          # config, security (jwt, hash), deps, errors
│   │   ├── db/            # session, base
│   │   ├── models/        # SQLAlchemy modelleri
│   │   ├── schemas/       # Pydantic şemaları
│   │   ├── api/v1/        # auth, devices, courses, enrollments,
│   │   │                  # sessions, attendance, export, admin, ws
│   │   ├── services/      # iş mantığı (device_lock, qr_token,
│   │   │                  # schedule_match, attendance, export, notify)
│   │   ├── tasks/         # oturum otomatik kapatma
│   │   └── cli.py         # create-superadmin, seed-demo
│   └── tests/
└── app/                   # Flutter (mobil + web)
    ├── pubspec.yaml
    ├── l10n.yaml
    ├── lib/
    │   ├── main.dart
    │   ├── core/          # api client, theme, router, storage, device_identity
    │   ├── l10n/          # app_tr.arb, app_en.arb
    │   ├── shared/        # widget'lar (AttendanceBar, ScheduleGrid, DayList…)
    │   └── features/
    │       ├── auth/
    │       ├── device_request/
    │       ├── student/   # home, scanner, my_courses, add_course, course_detail
    │       ├── teacher/   # home, start_session, qr_screen, courses, course_form,
    │       │              # section_detail, session_detail, export, device_requests
    │       ├── super_admin/
    │       └── settings/
    ├── assets/            # lottie, sesler, ikonlar
    └── test/
```

---

## 11. Yol Haritası & Görev Listesi

### Faz 0 — Kurulum
- [x] Monorepo klasör yapısı, `.gitignore`, `README.md`
- [x] `git init` + ilk commit
- [x] Backend: `uv` projesi, FastAPI iskeleti, `/health` endpoint'i
- [x] `docker-compose.yml` (PostgreSQL + api), `.env.example`
- [x] Alembic kurulumu
- [x] Flutter projesi (`android`, `ios`, `web` platformları)
- [x] Flutter: Riverpod, go_router, dio, tema (açık/koyu), l10n (TR/EN) iskeleti
- [x] Ruff + mypy + flutter analyze ayarları

### Faz 1 — Kimlik Doğrulama & Cihaz Kilidi
- [x] Model + migration: `users`, `devices`, `device_change_requests`
- [x] Şifre hash + JWT (access/refresh, `token_version`, `device_id` claim'leri)
- [x] `POST /auth/register` (öğrenci; benzersizlik kontrolleri)
- [x] `POST /auth/login` (cihaz bağlama mantığı: ilk giriş / eşleşme / `DEVICE_MISMATCH` / `DEVICE_TAKEN`)
- [x] `refresh`, `logout`, `me`
- [x] Cihaz doğrulama dependency'si (her korumalı istekte `X-Install-Id` kontrolü)
- [x] CLI: `create-superadmin`
- [x] `POST /super/teachers`
- [x] Testler: tüm cihaz senaryoları (ilk giriş, aynı cihaz, farklı cihaz, cihaz başkasına ait, yarış durumu)
- [x] Flutter: `DeviceIdentity` servisi (install_id üretimi, first-run Keychain temizliği, hardware_id)
- [x] Flutter: Giriş + Kayıt ekranları, form validasyonları
- [x] Flutter: Token saklama, dio interceptor (otomatik refresh, 401/403 yönlendirme)
- [x] Flutter: Rol bazlı yönlendirme (öğrenci / öğretmen / super admin)

> **Faz 1 notları:** Cihaz kilidi yalnızca öğrencilere uygulanır; öğretmenlerin `devices` kaydı yoktur (FCM token'ları için Faz 7'de ayrı çözüm gerekir). Öğrenciler `platform=web` ile giriş yapamaz (`PLATFORM_NOT_ALLOWED`). Hata gövdesi: `{"error": {"code", "message", "details"}}`; `DEVICE_MISMATCH` yanıtında `details.device_request_token` (15 dk) döner.

### Faz 2 — Cihaz Değişikliği Talebi
- [x] `device_request_token` (kısa ömürlü, yalnızca talep oluşturma yetkisi)
- [x] `POST /devices/change-requests` (mesaj ≤ 300 karakter, bekleyen talep varsa güncelle)
- [x] Talebin hedef öğretmenlerini belirleme (kayıtlı derslerin öğretmenleri / super admin) — öğretmen koşulu Faz 3'te eklendi
- [x] `approve` → eski cihazı pasifle, `token_version++`, yeni cihazı bağla (tek transaction)
- [x] `reject`
- [x] Testler: onay sonrası eski token'ın reddedilmesi, çift onay yarışı
- [x] Flutter: "Cihaz Uyuşmazlığı" ekranı + mesaj formu + "beklemede" durumu (periyodik kontrol)
- [x] Flutter (öğretmen): Cihaz Talepleri listesi + onay/ret + eski/yeni cihaz karşılaştırması

> **Faz 2 notları:** Girişte verilen `device_request_token` 15 dk geçerlidir; talep gönderilince 7 gün geçerli yeni bir token döner (öğrenci "beklemede" durumunu izleyebilsin, uygulama yeniden açılınca dönebilsin). Token yalnızca verildiği cihazdan (`X-Install-Id`) kullanılabilir. Bekleyen talebi olan cihazdan giriş `DEVICE_REQUEST_PENDING` döner. Onay, yeni cihaz bu arada başka öğrenciye bağlandıysa `DEVICE_TAKEN` (409) ile reddedilir ve talep beklemede kalır. Çift karar `REQUEST_ALREADY_DECIDED` (409). Ek uç: `GET /admin/students/{id}/devices` (FR-16).

### Faz 3 — Dönem, Ders, Şube, Program
- [x] Model + migration: `terms`, `courses`, `sections`, `schedule_slots`, `enrollments`
- [x] Dönem CRUD (super admin), aktif dönem
- [x] Ders oluşturma (şube + çoklu slot tek istekte), aynı kod → aynı ders altında gruplama
- [x] Saat çakışması kontrolü
- [x] Ders/şube güncelleme, silme/arşivleme
- [x] `GET /admin/schedule`
- [x] Öğrenci: `GET /courses/search?code=`, `POST /enrollments`, `DELETE /enrollments/{id}`, `GET /me/schedule`
- [x] Cihaz talebi yetkisi: `services/device_requests.visible_students()` → öğrencinin aktif kaydı olan derslerin öğretmenleri (FR-14); dersi olmayan öğrenci → super admin
- [x] Testler
- [x] Flutter: **Ders Ekle formu** (Ad*, Kod*, Şube, Derslik, devamsızlık hakkı (opsiyonel), ➕/➖ gün-saat satırları)
- [x] Flutter: Öğretmen "Derslerim" + şube detayı (öğrenci listesi)
- [x] Flutter: `ScheduleGrid` (geniş ekran haftalık ızgara) + `DayList` (telefon gün sekmeleri)
- [x] Flutter: Öğrenci "Ders Ekle" (kod arama → şube seç → katıl)
- [x] Flutter: Öğrenci ana sayfa programı

> **Faz 3 notları:**
> - Ek uçlar: `GET /terms/active`, `PUT /admin/terms/{id}` (aktif yapma dahil), `GET /me/enrollments`, `GET /admin/courses?term_id=&include_archived=`. Dönem silme yok (derslere bağlı).
> - `courses.is_archived` eklendi. `DELETE` şube/ders: kayıt geçmişi yoksa siler, varsa arşivler (`{"result": "deleted"|"archived"}`); arşivlenen şubedeki aktif kayıtlar kapanır (`left_at`). Faz 4'te yoklama oturumu kontrolü de eklenecek (`courses._has_history`).
> - Ders kodu normalleştirilir (`mat 101` → `MAT101`); öğrenci araması kod önekiyle çalışır (en az 2 karakter).
> - Aynı kodla ders açılırsa yeni şube mevcut derse eklenir; şube adı ders içinde benzersizdir (`SECTION_NAME_TAKEN`).
> - Çakışma kontrolü yalnızca öğretmen için (FR-23); öğrencinin farklı derslerinin çakışması engellenmez, programda yan yana gösterilir.
> - Yeni hata kodları: `NO_ACTIVE_TERM`, `SCHEDULE_CONFLICT`, `SECTION_NAME_TAKEN`, `COURSE_CODE_TAKEN`, `ALREADY_ENROLLED`, `TERM_CLOSED`, `TERM_NAME_TAKEN`, `SECTION_ARCHIVED`.
> - Flutter: super admin için Dönemler ve Öğretmenler ekranları da eklendi.

### Faz 4 — Yoklama Çekirdeği (QR)
- [x] Model + migration: `attendance_sessions`, `attendance_records`, `attendance_audit`, `scan_attempts`
- [x] `services/qr_token.py`: HMAC üretim/doğrulama, 5 sn periyot, 1 sn tolerans (ilk sürümde 10 sn / 2 sn)
- [x] `services/schedule_match.py`: şu anki zamana göre şube tespiti (15 dk önce → bitiş)
- [x] `GET /admin/sessions/suggest`, `POST /admin/sessions` (süre, `session_secret`, `server_time`)
- [x] `POST /admin/sessions/{id}/close` + kapanışta "Gelmedi" doldurma
- [x] Arka plan görevi: süresi dolan oturumları otomatik kapatma
- [x] `POST /attendance/scan` (6 adımlı kontrol zinciri, idempotent)
- [x] `WS /ws/sessions/{id}` canlı sayaç/katılımcı yayını
- [x] `GET /me/active-session`
- [x] Rate limit (scan + login)
- [x] Testler: süresi geçmiş QR, tolerans sınırı, kayıtsız öğrenci, tekrar okutma, kapalı oturum, yanlış cihaz
- [x] Flutter (öğretmen): "Yoklama Al" → otomatik ders kartı → süre seçimi
- [x] Flutter (öğretmen): **QR ekranı** — yerel TOTP üretimi, `AnimatedSwitcher` yumuşak geçiş, geri sayım halkası, "22/40", kalan süre, canlı liste, [Bitir]
- [x] Flutter (web): Projeksiyon / tam ekran modu
- [x] Flutter (öğrenci): "Yoklamaya Katıl" aktif/pasif durumu
- [x] Flutter (öğrenci): `mobile_scanner` tarayıcı ekranı, kamera izni akışı
- [x] Flutter (öğrenci): Başarı/hata overlay'i (Lottie + haptik + ses + sebep metni)
- [x] Saat senkronizasyonu (`server_time` offset)

> **Faz 4 notları:**
> - Okutma hata kodları: `QR_INVALID` (400), `QR_EXPIRED` (400), `SESSION_CLOSED` (409), `NOT_ENROLLED` (403), `ALREADY_MARKED` (409), `RATE_LIMITED` (429, `details.retry_after`). Her deneme `scan_attempts`'a yazılır.
> - Okutma ile kapanış yarışmaz: kapanış oturum satırını `FOR UPDATE`, okutmalar `FOR SHARE` kilitler. Süresi dolmuş ama henüz kapanmamış oturum okutmada kapalı sayılır; yeni yoklama başlatılırken otomatik kapatılır. Arka plan görevi (`main.lifespan`, 15 sn) kapanış zamanını `ends_at` olarak yazar.
> - Şube eşleşmesi `Europe/Istanbul` saatine göre (`TIMEZONE` ayarı). Ek uç: `GET /admin/sections/{id}/sessions` (Faz 5 de kullanacak).
> - WebSocket: tarayıcılar header gönderemediği için access token `?token=` ile; reddedilen bağlantı 4401/4403/4404 ile kapanır. İstemci koparsa detay isteğiyle (token da yenilenir) yeniden bağlanır.
> - **Tek süreç sınırı:** canlı yayın merkezi ve rate limit süreç belleğinde. Birden fazla API worker'ı çalıştırılacaksa Redis'e taşınmalı (Faz 8 dağıtım).
> - Lottie dosyası olmadığı için başarı/hata animasyonları yerleşik Flutter animasyonu; sesler `assets/sounds/*.wav` (üretilmiş kısa tonlar). Öğretmen QR ekranı açıkken ekran kapanmaz (`wakelock_plus`). QR her temada beyaz zemin üzerinde siyah.
> - Giriş rate limit'i yalnızca **başarısız** denemeleri sayar (kimlik başına 10, IP başına 200 / 5 dk); kampüs ağı veya ters proxy arkasında aynı IP'yi paylaşan öğrencilerin normal girişleri birbirini kilitlemez. Gerçek IP `X-Forwarded-For`'dan okunur: `FORWARDED_ALLOW_IPS` yalnızca proxy'nin adresi olmalı.
> - Android'de yedekleme kapalı (`allowBackup=false` + `data_extraction_rules.xml`): yeniden kurulum yeni cihaz sayılır (FR-13), Keystore'a bağlı güvenli depo başka cihaza taşınmaz.
> - FR-55 (yoklama başladı bildirimi) ve FR-64 (ana ekran kısayolu) Faz 7'de.

### Faz 5 — Devam Takibi & Düzenleme
- [x] Devamsızlık hesaplama servisi (kümülatif: açılan her oturum 1; opsiyonel hak sayısından düşer)
- [x] `GET /me/attendance`, `GET /me/attendance/{course_id}`
- [x] `GET /admin/sections/{id}/students` (devamsızlık özetli), oturum listesi/detayı
- [x] `PATCH /admin/records/{id}` + audit log
- [x] Testler
- [x] Flutter: `AttendanceBar` (yeşil / sarı / kırmızı)
- [x] Flutter (öğrenci): Derslerim kartları + ders detay geçmişi
- [x] Flutter (öğretmen): Oturum detayında dokunarak Geldi ↔ Gelmedi değiştirme
- [x] Flutter: Basit istatistik grafiği (`fl_chart`, oturum bazlı katılım oranı)

> **Faz 5 notları:**
> - Devamsızlık kümülatiftir (FR-80): oturum sayısı öğretmen yoklama açtıkça artar. "Gelmedi" oturum kapanınca yazılır; açık oturumda yalnızca okutanlar sayılır. Hak tanımlıysa renk: yeşil < %50 ≤ sarı < %100 ≤ kırmızı (hak 0 ise tek devamsızlık kırmızı); hak yoksa bar gösterilmez, yalnızca "X devamsızlık · Y oturum".
> - `courses.absence_limit_pct` → `courses.absence_limit` (opsiyonel sayı) migration'ı: eski yüzdeler sayıya çevrilemediği için mevcut derslerde hak boşalır (sınır yok).
> - Devamsızlık ders bazındadır: şube değiştiren öğrencinin eski şubedeki kayıtları da sayılır.
> - Ek uç: `GET /admin/sessions/{id}/records` (oturum yoklama listesi; açık oturumda okutmamışlar kayıtsız görünür ve değiştirilemez). `PATCH` aynı durumu tekrar gönderirse audit yazılmaz; değişen kayıt `source=manual` olur.
> - FR-82 bildirimleri (sınıra 1 kala / aşıldı; yalnızca hak tanımlı derslerde) Faz 7'de (`absence.update_record` ve oturum kapanışında tetiklenecek).

> **Ek değişiklik (2026-10-21, Faz 5 sonrası):** alt bar (Ana sayfa · Ders programım · Profil), FR-17 cihaz değiştirme izni, FR-18 e-posta/şifre değiştirme.
> - Uçlar: `PUT /me/password` (yeni token çifti döner), `PUT /me/email`, `POST`/`GET /me/device-transfer`. Hatalar: `WRONG_PASSWORD` (400, denemeler sınırlı), `LOGOUT_REQUIRED`, `TRANSFER_ALREADY_APPROVED`.
> - İzin talebine (FR-17) yalnızca super admin karar verir; listede `can_decide` alanı, öğretmenin onay/ret denemesi `SUPER_ADMIN_ONLY` (403). Öğretmenin rozeti yalnızca karar verebileceği talepleri sayar. Yeni cihazdan giriş talebine (FR-14) öğretmen karar vermeye devam eder.
> - `device_change_requests`: `kind` (`new_device` | `transfer`), `used_at`; izin talebinde yeni cihaz alanları izin kullanılınca dolar.
> - Cihaz başına tek oturum: bir cihazdan yeniden giriş, o cihazın önceki (çıkış yapılmamış) oturumlarını kapatır; böylece "eski cihazdan çıkış yap" koşulu uygulama silinmiş cihazlarda kilitlenmez.

### Faz 6 — Export
- [x] `services/export.py`: matris oluşturma (ders veya şube, tarih aralığı)
- [x] CSV (UTF-8 BOM, `;` ayraç)
- [x] XLSX (`openpyxl`, başlık stili, yeşil/kırmızı hücreler, sütun genişlikleri, dondurulmuş başlık)
- [x] Testler (Türkçe karakter, boş aralık, şubesiz ders)
- [x] Flutter: Export ekranı (ders/şube, tarih aralığı, format) — mobilde paylaş, web'de indir

> **Faz 6 notları:**
> - `GET /admin/export?course_id=&section_id=&date_from=&date_to=&format=csv|xlsx` (planla aynı; tarih parametreleri `date_from`/`date_to`). Aralık verilmezse dönemin tamamı; ters aralık `INVALID_DATE_RANGE` (422). Yalnızca **kapanmış** oturumlar sütun olur; aynı güne iki oturum düşerse sütunda saat de yazar.
> - Satırlar: kapsamdaki şubelerin şu anki öğrencileri + aralıkta kaydı olanlar (dersten ayrılmış öğrenciler de görünür). Öğrencinin o oturumda kaydı yoksa (o şubede/derste değildi) hücre boş. Devamsızlık % = gelmedi / (geldi + gelmedi).
> - Formül enjeksiyonu: öğrencinin girdiği ad `=`, `+`, `-`, `@` ile başlarsa CSV'de `'` öneki eklenir, XLSX'te hücre metin olarak yazılır.
> - Dosya adı Türkçe karakterli olabilir (`Content-Disposition` hem ASCII hem `filename*=UTF-8''`).
> - Flutter: ders detayındaki ⬇ simgesi → Export ekranı. Mobilde paylaşım menüsü (`share_plus`), web'de doğrudan indirme. İstemci, bayt yanıtlarındaki hata gövdesini de çözer (süresi dolan token export sırasında da yenilenir).

### Faz 7 — Bildirimler & Mobil Detaylar
- [~] Firebase projesi, Android `google-services.json`, iOS `GoogleService-Info.plist` + APNs anahtarı — **proje sahibinin hesaplarıyla yapılacak** (Firebase + Apple Developer). Kod hazır; adımlar README → "Push bildirimlerini etkinleştirme" (`flutterfire configure`, APNs .p8, Xcode Push Notifications yeteneği, `FIREBASE_CREDENTIALS`)
- [x] Backend: `services/notify.py` (`firebase-admin`), FCM token kaydı
- [x] Tetikleyiciler: yoklama başladı, 1 hak kaldı, sınır aşıldı, cihaz talebi geldi, talep onaylandı/reddedildi
- [x] Flutter: FCM kurulumu, izin isteme, ön plan bildirimleri (`flutter_local_notifications`), bildirime dokununca ilgili ekrana yönlendirme
- [x] Flutter: `quick_actions` → "Yoklamaya Katıl" kısayolu → direkt tarayıcı
- [x] Tüm metinlerin TR/EN çevirisinin tamamlanması
- [x] Dark mode son kontroller (QR ekranında QR her zaman beyaz zemin üzerinde siyah)

> **Faz 7 notları:**
> - Firebase yapılandırılana kadar bildirimler kapalıdır ama hiçbir şey bozulmaz: istemci `PushService.create()` sessiz servise düşer (`lib/firebase_options.dart` yer tutucu), sunucu bildirimleri `notifications_log`'a `skipped` yazar.
> - Hedefleme: firebase-admin 7 / firebase_messaging 17 ile **FID** (Firebase kurulum kimliği; istemcide `register()` → `onRegistered`, sunucuda `Message(fid=…)`). Eski "registration token" yöntemleri kullanımdan kalktığı için kullanılmadı.
> - **Şema sapması:** plandaki `devices.fcm_token` yerine `push_tokens` tablosu (tüm roller; öğretmenlerin `devices` kaydı yok). Öğrencide token bağlı cihaza işaret eder; cihaz değişince (onay / izin kullanımı) eski cihazın token'ları silinir. Çıkışta (`POST /auth/logout` → `fcm_token`) token silinir. Geçersiz token'lar gönderimde temizlenir.
> - `PUT /devices/fcm-token {token, platform, locale}`; bildirim metni token'ın diline göre (TR/EN), uygulama dili değişince yeniden kaydedilir.
> - Tetikleyiciler: yoklama başladı → şubedeki öğrenciler; devamsızlık eşiği tam geçildiğinde (hak 1 kaldı / sınır aşıldı, yalnızca hak tanımlı derslerde; kapanışta ve elle "Gelmedi"de) → öğrenci; yeni cihaz talebi → dersin öğretmenleri (dersi yoksa super admin); izin talebi → super admin; karar → öğrenci (yeni cihaz talebinde talepte gönderilen yeni cihaz token'ına).
> - Gönderim arka planda, ayrı veritabanı oturumuyla; uygulama kapanırken kuyruk boşaltılır.
> - Bildirime dokununca: yoklama → tarayıcı, devamsızlık → ders detayı, talep → Talepler, karar → ilgili ekran. Uygulama açıkken `flutter_local_notifications` ile gösterilir.
> - Ana ekran kısayolu (FR-64) yalnızca öğrenci girişliyken; uygulama kapalıyken kısayoldan açılınca giriş sonrası tarayıcıya gider.
> - Web'de push (VAPID + service worker) kapsam dışı.
> - **iOS:** Firebase Apple SDK'nın CocoaPods sürümleri kullanımdan kalkıyor (Ekim 2026 sonrası yeni sürüm yok). Şu an çalışıyor; Faz 8'de Flutter'ın Swift Package Manager desteğine geçilmeli. Bu makinede CocoaPods dizini eski olduğu için bir kez `pod install --repo-update` gerekti.
> - Çeviri denetimi: TR/EN 300 anahtar birebir; kodda çevrilmemiş görünür metin yok; sunucunun tüm hata kodlarının istemcide karşılığı var (iç savunma kodu `REQUEST_INCOMPLETE` genel mesaja düşer). Koyu tema ekran görüntüleriyle kontrol edildi (QR her temada beyaz zemin üzerinde siyah).

### Faz 8 — Kalite, Dağıtım
- [x] Backend uçtan uca test: kayıt → derse katıl → yoklama → okut → kapat → export
- [x] Flutter widget testleri (form, bar, QR ekranı)
- [x] Yük testi: 300 eşzamanlı okutma (`locust`)
- [x] Güvenlik kontrolü: yetki sınırları (öğretmen başka öğretmenin dersini göremez), rate limit, input validasyonu
- [x] `Caddyfile` + production `docker-compose` + Flutter Web build'inin sunulması
- [x] CLI: `seed-demo` (demo öğretmen, ders, öğrenciler)
- [x] GitHub Actions CI
- [x] Android release build (imzalama) + iOS build (Xcode, signing)
- [x] README: kurulum, çalıştırma, dağıtım talimatları

> **Faz 8 notları:**
> - Uçtan uca test (`tests/test_e2e.py`) yalnızca HTTP API'si üzerinden: super admin dönem + öğretmen açar → öğretmen ders açar → öğrenciler kayıt olur, ders kodu ile bulup katılır → ders saatinde şube önerilir → yoklama → QR okutma (eski QR reddedilir) → kapanış ("Gelmedi") → devamsızlık özeti → CSV/XLSX export.
> - Form, bar ve QR ekranı testleri önceki fazlarda yazılmıştı; eksik kalan super admin ekranları (dönem ekleme/düzenleme, öğretmen oluşturma) eklendi.
> - **Güvenlik kontrolü** (`tests/test_security.py`): uç listesi OpenAPI şemasından alınır → her korumalı uç token'sız/sahte token'la 401; rol sınırları (öğrenci → öğretmen/super uçları 403, öğretmen → super ve öğrenci uçları 403); başka öğretmenin ders/şube/oturum/kayıt/export/WS'si 404 (varlığı sızmaz, hiçbir şey değişmez); öğrenci başkasının kaydını silemez; çalınan token başka cihazdan kullanılamaz; girdi doğrulaması. Bulunan ve düzeltilen açıklar: **kayıt ucunda rate limit yoktu** (IP başına eklendi), **cihaz talepleri her gönderimde yeniden bildirim yolluyordu** (öğrenci başına sınır), üretimde `/docs` ve `/openapi.json` kapatıldı.
> - **Yük testi** (`loadtest/locustfile.py`, `uv run --group load locust …`): ilk koşuda 300 eşzamanlı girişin 75'i 500 verdi — Argon2 olay döngüsünü bloke ediyor ve hash süresince veritabanı bağlantısı tutuluyordu, havuz (5+10) tükendi. Düzeltme: hash/doğrulama thread'de (`asyncio.to_thread`), girişte hash öncesi bağlantı havuza bırakılır, havuz boyutu ayarlanabilir (`DB_POOL_SIZE`=10, `DB_MAX_OVERFLOW`=20). Sonuç (Apple M4, tek uvicorn süreci): **300/300 okutma başarılı, medyan 560 ms, en yavaş 914 ms**; 300 eşzamanlı giriş medyan ~8 sn (cihaz başına bir kez).
> - **Dağıtım:** `docker-compose.prod.yml` (db + api + web), `deploy/web.Dockerfile` (Flutter Web derlemesi + Caddy), `Caddyfile` (otomatik HTTPS, `/api` → FastAPI, SPA yönlendirmesi, güvenlik başlıkları, 1 MB istek sınırı, günlükte `?token=` ve `Authorization` gizlenir). Yalnızca Caddy dışarıya açık; API tek süreç (canlı akış + rate limit süreç belleğinde → çok worker için Redis). Caddyfile gerçek Caddy 2.11 ile doğrulandı ve yerelde denendi; Docker bu makinede kurulu olmadığı için imajlar ilk kez CI'da derlenecek.
> - `seed-demo`: aktif dönem yoksa açar, `ogretmen@demo.edu.tr`, her gün 08:00–22:00 programlı `DEMO101`, `--students N` öğrenci (şifre `demo1234`); tekrar çalıştırılabilir, üretimde `--force` ister.
> - CI (`.github/workflows/ci.yml`): backend (ruff, mypy, pytest + PostgreSQL servisi), app (analyze, format, test, web build), Docker imajları + Caddyfile + compose doğrulaması.
> - **Android:** `key.properties` (git dışında, örneği `android/key.properties.example`) varsa release imzası, yoksa debug imzası. Gradle JDK 17/21 ister (JDK 25 desteklenmiyor). Release derlemesi JDK 17 ile doğrulandı (`app-release.apk`). `permission_handler_android` 14.x AGP 9 + compileSdk 37 istediği için `dependency_overrides` ile 13.0.1'de tutuldu (AGP 9'a geçilince kaldırılabilir). Bu makinede `flutter build apk`, Android Studio araması (Spotlight/`mdfind`) takıldığı için `android/` içinde `./gradlew assembleRelease` ile derlendi.
> - **iOS:** `flutter build ios --release --no-codesign` başarılı (Xcode 27.1). Mağaza için imzalama (Team, Bundle ID, Push yeteneği) Apple Developer hesabıyla yapılır; adımlar README'de.
> - **Faz 8 sonrası eklenenler (eksik kapatma):**
>   - **Şifre sıfırlama** (§13 madde 4 hiç kodlanmamıştı): `POST /admin/users/{id}/reset-password` → geçici şifre (12 karakter, karışan harfler yok), tüm oturumlar kapanır. Öğretmen yalnızca aktif dönemde dersine kayıtlı öğrencileri, super admin herkesi (kendisi hariç) sıfırlar; yetkisiz hedef 404. Uygulamada öğretmen için şube öğrenci listesinde ⋮ menüsü, super admin için yeni **Kullanıcılar** ekranı.
>   - **Hesabı devre dışı bırakma:** `PUT /super/users/{id}/active` — girişte `ACCOUNT_DISABLED`, oturumlar kapanır, push token'ları silinir; geçmiş korunur, yeniden etkinleştirilebilir. `GET /super/users?q=&role=` arama (ad soyad, e-posta, öğrenci no; LIKE jokerleri kaçışlı).
>   - **Veritabanı yedeği:** prod compose'a `backup` servisi (`deploy/backup.sh`: günlük `pg_dump -Fc`, 14 gün saklama, yarım yedek görünmez), `deploy/restore.sh`. Yedek → boş veritabanına geri yükleme yerelde denendi (satır sayıları ve migration sürümü aynı). Sunucu dışı kopya README'de (rsync/rclone örneği).
>   - Kullanıcılar ekranında devre dışı rozeti `ListTile` sağında satırı aşırı uzatıyordu (testte yakalandı), başlığa taşındı. Bildirimler (snackbar) artık kuyrukta beklemez, yenisi eskisinin yerine geçer.
>   - **Veritabanı bütünlüğü ve bakım:** API'nin uyguladığı kurallar CHECK kısıtı olarak veritabanına taşındı (e-posta küçük harf, öğrenci ⇔ öğrenci no, dil `tr`/`en`, oturum bitişi başlangıçtan sonra). Migration önce var olan veriyi düzeltir (e-posta küçük harfe, öğretmenlerdeki öğrenci no silinir, geçersiz dil → `tr`); düzeltilemeyen ihlalde (öğrenci no'suz öğrenci, harf farkıyla tekrar eden e-posta) açık hatayla durur. **Günlük temizlik** (lifespan görevi, `services/maintenance.py`): süresi dolan refresh token'lar (iptal edilmiş ama süresi dolmamışlar tekrar kullanım tespiti için kalır), `LOG_RETENTION_DAYS` (400) günden eski okutma denemeleri ve bildirim kayıtları silinir; yoklama kayıtları, denetim izi ve cihaz geçmişi silinmez. `alembic check` sapma yok; sıfırdan kurulum ve tam geri alma/yeniden kurma denendi.
>   - **Veri saklama (karar, 2026-10-24):** öğrenci verisi süresiz saklanır; **yalnızca super admin öğrenciyi silebilir**, silinmedikçe kalır. Silme kalıcıdır: hesap, yoklama kayıtları (ve düzeltme geçmişi), ders kayıtları, cihazlar, talepler, token'lar, bildirim kayıtları ve okutma denemeleri birlikte silinir. Öğretmen silemez; öğretmen/super admin hesapları silinmez, devre dışı bırakılır. (Günlük temizlik yalnızca teknik kayıtları — süresi dolan token, eski okutma denemesi ve bildirim günlüğü — siler.)
> - **Web paneli (öğretmen + super admin, 2026-10-24):** 900 px üstünde masaüstü düzeni; telefonda her şey eskisi gibi (alt bar).
>   - **Gezinme:** sol menü (Genel bakış, Derslerim, Ders programım, Talepler + super admin için Kullanıcılar, Öğretmenler, Dönemler, Profil). Ders sayfalarında solda ders/şube ağacı, sağda detay.
>   - **Gösterge paneli:** bugünkü dersler (şu anki derste tek tıkla Yoklama Al), açık yoklamalar, son 10 yoklamanın katılım grafiği, devamsızlık riski olan öğrenciler, bekleyen talepler; super admin'e sistem özeti. Yeni uçlar: `GET /admin/dashboard`, `GET /super/stats`.
>   - **Tablolar:** şube öğrencileri (arama, "yalnızca riskli", sütuna göre sıralama); ekranda devam tablosu (`GET /admin/attendance-matrix`, hücreye tıklayınca Geldi ↔ Gelmedi, geri al); Kullanıcılar tablosu (sayfalama `offset/limit`, çoklu seçimle toplu devre dışı bırakma/etkinleştirme).
>   - **QR ekranı:** kalan süre çubuğu; süreyi uzat (+5/10/15 dk, toplam en fazla 4 saat; `POST /admin/sessions/{id}/extend`); Katılmayanlar sekmesinden elle "Geldi" (`POST /admin/sessions/{id}/mark-present`, kaynak `manual`, canlı ekrana düşer); kısayollar F (tam ekran), + (5 dk uzat), Esc (tam ekrandan çık). Esc bilerek "Bitir" yapmaz (yanlışlıkla kapanmasın).
>   - **Yükleme ve boş durumlar:** yüklenirken iskelet; boş durumlar ne yapılacağını söyler ve asıl işe düğmeyle götürür (Ders ekle, Derse katıl, Yoklama Al, Dönem oluştur…).
> - **Web paneli eklemeleri (2026-10-24):**
>   - **Tüm dersler ve ders devri (super admin):** `GET /super/courses` (aktif dönem; öğretmene ve kod/ada göre süzme), `POST /super/courses/{id}/transfer` — ders şubeleri, öğrencileri ve yoklama geçmişiyle başka öğretmene geçer. Hedef aktif bir öğretmen olmalı (`TEACHER_NOT_FOUND`), aynı dönemde aynı kodla dersi olmamalı (`COURSE_CODE_TAKEN`), programı çakışmamalı (`SCHEDULE_CONFLICT`). Öğretmen ayrıldığında derslerin sahipsiz kalması sorununu çözer.
>   - **Öğrenci detayı:** `GET /admin/students/{id}` — aktif dönemdeki dersleri (öğretmen yalnızca kendi derslerini, super admin tümünü görür), ders başına devamsızlık ve oturum geçmişi, cihaz geçmişi. Yetkisiz öğrenci 404. Öğrenci adına tıklanarak açılır: pano (riskli öğrenciler), şube öğrencileri, devam tablosu, Kullanıcılar.
>   - **Tema:** mor/indigo yerine açık mavi (gök mavisi, ana renk `#0284C7`) ve beyaz; zemin çok açık mavi-gri, kartlar beyaz ve ince kenarlıklı, seçili öğeler açık mavi. Koyu temada lacivert yüzeyler. Uygulama simgesi henüz indigo.
> - **Öğrenci uygulaması eklemeleri (2026-10-25):**
>   - **Açık yoklamayı fark etme:** uygulama açıkken 5 sn'de bir kontrol (arka planda durur, öne gelince hemen kontrol), "X yoklaması açık · Şimdi katıl" şeridi ve titreşim. Push kurulu olmasa da çalışır.
>   - **Şimdi / sıradaki ders kartı:** ana sayfanın üstünde; kalan süre veya başlamaya kalan süre; bugün yoksa sonraki günün ilk dersi.
>   - **Devamsızlık uyarısı:** hakkı 1 kalan / biten / aşılan ders için ana sayfada sarı/kırmızı kart.
>   - **Devam özeti** (`/student/attendance`): genel katılım yüzdesi, dersler en riskli önce, aylık takvim (yeşil / karışık / kırmızı gün, güne dokununca oturumlar). Yeni uç: `GET /me/attendance-history`.
>   - **Ders hatırlatıcısı:** Profil → Bildirimler'den açılır (bildirim izni istenir); her ders saatinden 10 dk önce haftalık yerel bildirim, Europe/Istanbul saatine göre (telefonun saat dilimi farklı olsa da doğru). Firebase gerektirmez; Android'de yeniden başlatmada yeniden kurulur. Ders programı değişince yeniden kurulur, çıkışta silinir. Dokununca ders sayfası açılır.
>   - **QR ile derse katılma:** öğretmen şube sayfasında katılım QR'ı gösterir (`YKLJ1|şube|ders kodu`; gizli bilgi yok, katılım zaten açık), öğrenci Ders Ekle → QR ile katıl. Yoklama tarayıcısında okutulursa doğru yere yönlendiren mesaj.
>   - **Bildirim kutusu:** zil simgesi + okunmamış rozeti (son görülen cihazda saklanır), `GET /me/notifications` (notifications_log'dan, kullanıcının dilinde); push gönderilmemiş bildirimler de görünür. Dokununca ilgili ekran.
>   - **Şifremi unuttum:** giriş ekranında; şifrenin öğretmen/yönetici tarafından sıfırlandığını açıklar.
>   - Testte bulunan: devamsızlık barı ve takvim başlığı dar ekranda (360 dp) taşıyordu, katılım QR'ı diyaloğu küçük ekranda; düzeltildi.
>   - Giriş ekranı: klavye açılınca "Giriş Yap" butonu klavyenin altında kalıyordu; artık otomatik kaydırılır.
> - **Yoklama QR'ı ile otomatik kayıt (2026-10-25, FR-61 değişikliği):** Kayıtlı olmayan öğrenci yoklama QR'ını okutunca aynı işlemde QR'ın şubesine kaydedilir ve yoklamaya eklenir; kayıtlıysa yalnızca yoklamaya eklenir. Aynı dersin başka şubesine kayıtlıysa reddedilir (`409 OTHER_SECTION`). Yeni kaydolan öğrenciye şubenin daha önce kapanmış tüm oturumları için "Gelmedi" (`source=auto`) yazılır; bu yüzden eşik bildirimi son duruma göre bir kez gönderilir. Öğretmen ders bazında kapatabilir (`courses.qr_auto_enroll`, varsayılan açık; kapalıysa eskisi gibi `403 NOT_ENROLLED`). Normal yoldan (ders arama / katılım QR'ı) kaydolana geriye dönük devamsızlık yazılmaz.
> - **Kullanıcıya kalan (hesap gerektirir):** Play Console yükleme anahtarı, Apple Developer hesabı + Xcode imzalama/Push yeteneği, Firebase projesi (Faz 7), sunucu + alan adı.
> - **Plan dışı, karar bekleyen:** iOS Firebase'in CocoaPods'tan Swift Package Manager'a taşınması.
> - Not: §9'daki `slowapi`, `apscheduler`, `testcontainers` yerine süreç içi rate limiter, lifespan arka plan görevi ve geçici PostgreSQL kümesi (CI'da servis konteyneri) kullanıldı.

---

## 12. Riskler & Notlar

| Risk | Etki | Önlem |
|---|---|---|
| Öğrenci telefonunu sınıftaki arkadaşına verip okutturması | Orta | Cihaz kilidi tek hesap/tek cihaz sağlar; telefonun fiziksel olarak verilmesi engellenemez (ileride biyometrik onay eklenebilir) |
| Sınıftaki öğrencinin QR'ı canlı görüntülü aramayla dışarıya yayınlaması | Düşük-Orta | 5 sn rotasyon zorlaştırır; ileride Bluetooth yakınlık kontrolü eklenebilir |
| Cihaz/sunucu saat farkı | Orta | `server_time` offset + 1 sn tolerans |
| Root'lu cihazda `install_id` taklidi | Düşük | `hardware_id` ikincil kontrol; ileride Play Integrity / App Attest |
| iOS Keychain'in uninstall sonrası kalması | Düşük | First-run bayrağı ile temizlik |
| iOS push için Apple Developer hesabı gerekliliği | Orta | Dağıtım öncesi hesap açılmalı |
| Kalabalık derste aynı anda okutma yükü | Orta | Async FastAPI, indeksler, idempotent upsert, yük testi |

## 13. Varsayımlar (değiştirmek istersen söyle)
1. Öğretmen hesaplarını **Super Admin** oluşturur; Super Admin ilk kurulumda CLI ile yaratılır.
2. Giriş: **e-posta veya öğrenci no + şifre**, JWT.
3. Öğrenci e-postası için doğrulama maili v1'de yok; istenirse üniversite domain kısıtı (örn. `@ogr.universite.edu.tr`) eklenebilir.
4. Şifre sıfırlama v1'de **öğretmen/super admin üzerinden** (e-posta altyapısı sonraki sürüm).
5. Bir öğrenci bir derste yalnızca **bir şubeye** kayıtlı olabilir.
6. Öğrencinin derse katılması öğretmen onayı gerektirmez.

## 14. Sonraki Sürüm Fikirleri (v2)
- [ ] Bluetooth (BLE) yakınlık doğrulaması
- [ ] Face ID / parmak izi ile katılım onayı
- [ ] Play Integrity / App Attest
- [ ] Sahte konum / VPN / root tespiti
- [ ] E-posta doğrulama + şifre sıfırlama maili
- [ ] Mazeret (rapor) yükleme ve "İzinli" durumu
- [ ] Öğretmen istatistik paneli (en çok devamsızlık yapanlar, trendler)
- [ ] Öğrenci CSV toplu içe aktarma
