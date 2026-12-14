# Google Play'e yayın rehberi

BudgetBuddy, Play Store'da **Flutter** uygulaması olarak yayınlanır (`apps/mobile/`).
Uygulama, web sitesiyle aynı API'yi kullanır; kendi ekranları vardır. Bu yüzden:

- **Yalnızca API ya da veritabanı değişirse** yeni paket gerekmez; web deploy'u yeter.
- **Mobil ekran değişirse** yeni paket derlenip Play'e yüklenir.
- Yeni paket yeni bir API'ye ihtiyaç duyuyorsa **önce migration, sonra web deploy'u, en son Play** yapılır.
  Eski sürümler bir süre kullanılmaya devam eder; API değişiklikleri geriye uyumlu olmalıdır.

Eski Capacitor (`mobile/`) ve Trusted Web Activity (`android/`) projeleri repodan kaldırıldı.

| Bilgi | Değer |
| --- | --- |
| Paket adı | `com.melisauyar.budgetbuddy` (bir kez seçilir, sonra değiştirilemez) |
| Hedef ve en düşük API | Flutter'ın varsayılanları (`apps/mobile/android/app/build.gradle.kts`); Flutter sürümü `.github/workflows/android.yml` içinde |
| İzinler | İnternet (manifestte); eklentiler derlemede başka izin ekleyebilir |
| Paket | GitHub Actions → **Android app bundle** → imzalı `.aab` |

## 0. Tek seferlik hazırlık

1. **Yükleme anahtarı:** `budgetbuddy-upload.p12` ve parolası güvenli bir yerde
   (şifre yöneticisi) saklanmalı. Repoya **asla** konmaz.
2. **GitHub secret'ları** (Settings → Secrets and variables → Actions):
   `ANDROID_UPLOAD_KEYSTORE_BASE64`, `ANDROID_UPLOAD_KEYSTORE_PASSWORD`,
   `ANDROID_UPLOAD_KEY_ALIAS` (= `upload`).
3. **Supabase:** `supabase/migrations/0016_error_events_retention.sql` çalıştırılmış olmalı.

## 1. Geliştirici hesabı

1. https://play.google.com/console → **Kişisel (Personal)** hesap, tek seferlik 25 USD.
2. Kimlik ve iletişim doğrulamasını tamamla (birkaç gün sürebilir).
3. Kişisel hesaplar için kural: üretime çıkmadan önce **en az 12 test kullanıcısı,
   14 gün kesintisiz** kapalı testte kalmalı. Sonra "Üretim erişimi başvurusu" yapılır.

## 2. Uygulamayı oluştur

**Uygulama oluştur** → Ad: `BudgetBuddy: Bütçe Takibi` · Varsayılan dil: Türkçe ·
Uygulama · Ücretsiz. Ücretsiz olarak yayınlanan uygulama sonradan ücretliye
çevrilemez; ileride abonelik eklemek ise mümkündür.

## 3. Paketi derle

1. GitHub → **Actions → Android app bundle → Run workflow**, dal `main`.
2. Alanlar:

| Alan | Değer |
| --- | --- |
| `versionCode` | Son yüklenenden büyük tam sayı (1.2.16 için 216) |
| `versionName` | Kullanıcının gördüğü sürüm (`1.2.16`) |
| `apiUrl` | `https://budgetbuddy.melisauyar.com` |
| `supabaseUrl` | `https://auth.melisauyar.com` (VDS'teki üretim Supabase'i; 2026-12-01'den beri İrlanda projesi kullanılmıyor) |
| `supabasePublishableKey` | VDS'teki `ANON_KEY`'in **tamamı**; `SERVICE_ROLE_KEY` veya başka bir gizli anahtar asla girilmez |
| `googleWebClientId` | Google **web** istemci kimliği |
| `receiptScanEnabled` | Fiş tarama için işaretli |

   Bu değerler sitenin zaten herkese açık sunduğu istemci ayarlarıdır. Anahtar eksik
   kopyalanırsa uygulama açılır ama giriş yapılamaz; derlemeden önce uzunluğunu kontrol et.
3. Bitince çalışmanın sayfasından `budgetbuddy-<sürüm>-<kod>` paketini indir (zip içinde `app-release.aab`).

## 4. Kapalı test

1. **Test et ve yayınla → Kapalı test** → yeni sürüm → `.aab` dosyasını yükle, sürüm notunu dil etiketiyle yaz (ör. `<en-US>…</en-US>`, dil başına en çok 500 karakter).
2. **Play Uygulama İmzalama**'yı kabul et (Google uygulama imzalama anahtarını kendisi saklar).
3. Test kullanıcılarının Gmail adreslerini bir listeye ekle, katılım bağlantısını onlara gönder.
   12 kişi bağlantıdan katılıp uygulamayı yüklemeli ve 14 gün testte kalmalı.

## 5. Google ile girişi Play imzasına bağla

Play, uygulamayı kendi **uygulama imzalama anahtarı** ile yeniden imzalar. Google ile
giriş, Google Cloud'daki Android OAuth istemcisinde bu anahtarın SHA-1'i yoksa
mağazadan yüklenen uygulamada çalışmaz.

1. Play Console → **Test et ve yayınla → Uygulama bütünlüğü → Uygulama imzalama**.
2. **Uygulama imzalama anahtarı sertifikası** ve **Yükleme anahtarı sertifikası**
   altındaki **SHA-1** değerlerini kopyala.
3. Google Cloud Console → **Credentials** → paket adı `com.melisauyar.budgetbuddy` olan
   Android OAuth istemcisi. Bir istemci tek SHA-1 alır: her SHA-1 için aynı paket adıyla
   ayrı bir Android istemcisi oluştur (debug anahtarınınki zaten var).
4. Kapalı testten yüklenen uygulamada **Google ile devam et**'i dene.

## 6. Mağaza kaydı

**Grafikler** (`android-assets/`): uygulama ikonu `play-store-icon-512.png`, öne çıkan
grafik `feature-graphic-1024x500.png`. **Telefon ekran görüntüleri:** en az 2 (önerilen 4–8),
gerçek uygulamanın güncel sürümünden: Genel Bakış, Analiz, Bütçeler, Hedefler, Düzenli Ödemeler, Dilek Listeleri.

### Türkçe (varsayılan)

- **Uygulama adı (≤30):** BudgetBuddy: Bütçe Takibi
- **Kısa açıklama (≤80):** Gelir-gider takibi, bütçe, birikim hedefleri ve aile bütçesi tek yerde.
- **Tam açıklama:**

> BudgetBuddy, karmaşık tablolar olmadan paranı yönetmen için tasarlanmış sade bir kişisel finans uygulaması.
>
> • Gelir ve giderlerini kolayca kaydet, kategorilere ayır
> • Genel ve kategori bütçeleri oluştur, limite yaklaşınca uyarı al
> • Birikim hedefleri belirle, ayda ne kadar ayırman gerektiğini gör
> • Gün gün ve aylık analizlerle paranın nereye gittiğini anla
> • Kira, maaş ve abonelikler için talimat oluştur, ödeme hatırlatması al
> • Nakit, banka, birikim ve kredi kartı hesaplarını tek ekranda gör
> • Aile grubu kur: ortak harcamaları, alışveriş ve dilek listelerini, seçtiğin hedefleri paylaş
> • Fişini tara, tutarı otomatik doldur
> • CSV ile içe ve dışa aktar
> • Harcamalarını yapay zekâ asistanına sor, sade açıklamalar al
> • Türkçe, İngilizce ve Almanca
>
> BudgetBuddy banka hesaplarına bağlanmaz, kart bilgisi istemez ve para transferi yapmaz. Verilerin yalnızca senin ve izin verdiğin aile üyelerinin erişimindedir. Yapay zekâ yanıtları yatırım tavsiyesi değildir.
>
> Lansman döneminde tüm özellikler ücretsiz.

### English

- **App name:** BudgetBuddy: Budget Tracker
- **Short description:** Track income and expenses, budgets, savings goals and family finances.
- **Full description:**

> BudgetBuddy is a simple personal finance app that helps you manage money without complicated spreadsheets.
>
> • Record income and expenses and organize them by category
> • Create overall and category budgets and get warned before you overspend
> • Set savings goals and see how much to put aside each month
> • Understand your spending with daily and monthly analytics
> • Schedule rent, salary and subscriptions and get payment reminders
> • See cash, bank, savings and credit card accounts in one place
> • Create a family group to share expenses, shopping lists, wishlists and the goals you choose
> • Scan a receipt to fill in the amount
> • Import and export CSV
> • Ask the AI assistant about your spending in plain language
> • Turkish, English and German
>
> BudgetBuddy does not connect to your bank, never asks for card details and cannot move money. Your data is visible only to you and the family members you invite. AI answers are not investment advice.
>
> Every feature is free during launch.

## 7. Uygulama içeriği (App content)

| Bölüm | Cevap |
| --- | --- |
| Gizlilik politikası | https://budgetbuddy.melisauyar.com/privacy |
| Reklamlar | Uygulama reklam içermiyor |
| Uygulama erişimi | "Bazı işlevler kısıtlı": inceleme ekibi için bir test hesabı (e-posta + şifre) gir |
| İçerik derecelendirmesi | Anketi doğru yanıtla (şiddet, kumar vb. yok; kullanıcılar arası paylaşım: aile grubu içinde var) |
| Hedef kitle | 18 ve üzeri |
| Haber uygulaması | Hayır |
| Finansal özellikler beyanı | Uygulama para tutmaz, kredi vermez, yatırım/kripto/ödeme işlemi yapmaz. Listede bütçe veya kişisel finans yönetimi seçeneği varsa onu, yoksa "finansal özellik yok"u seç |
| Sağlık uygulaması | Hayır |
| Hükümet uygulaması | Hayır |
| Hesap silme | Uygulama içi: Ayarlar → Hesabı sil. Web: https://budgetbuddy.melisauyar.com/account-deletion |

### Veri güvenliği (Data safety)

Genel: veriler aktarım sırasında **şifreleniyor (HTTPS)**; kullanıcı **silme talep edebilir**;
veriler **üçüncü taraflarla paylaşılmıyor** (Supabase, Keyubu, Groq, Sentry, Resend
yalnızca BudgetBuddy adına işlem yapan hizmet sağlayıcılardır; Google'ın tanımında
bu "paylaşım" sayılmaz).

| Veri türü | Toplanıyor | Amaç | Zorunlu mu |
| --- | --- | --- | --- |
| Ad | Evet | Hesap yönetimi, uygulama işlevi | Evet |
| E-posta adresi | Evet | Hesap yönetimi, uygulama işlevi | Evet |
| Diğer finansal bilgiler (kullanıcının girdiği işlemler, bütçeler, hedefler) | Evet | Uygulama işlevi | Evet |
| Fotoğraflar (fiş görselleri, profil fotoğrafı) | Evet | Uygulama işlevi | Hayır (isteğe bağlı) |
| Diğer kullanıcı içeriği (AI asistanı soruları) | Evet | Uygulama işlevi | Hayır (isteğe bağlı) |
| Kilitlenme günlükleri, tanılama | Evet | Uygulama işlevi (hata giderme) | Evet |

Konum, kişiler, rehber, mesajlar, sağlık, ödeme/kart bilgisi **toplanmıyor**.
IP adresi yalnızca kötüye kullanımı önlemek için en fazla bir gün tutulur.

## 8. Üretime çıkış

12 test kullanıcısı 14 gün tamamladıktan sonra: **Kontrol paneli → Üretim erişimi başvurusu**.
Onaydan sonra **Üretim → Yeni sürüm** ile kapalı testteki paketi üretime taşı.
İlk incelemeler genellikle birkaç gün sürer.

## Actions olmadan derleme

GitHub Actions kullanılamıyorsa paket, workflow'daki Flutter sürümü, JDK ve Android SDK olan
bir makinede derlenir. Komutların ve imzalamanın güncel hâli `.github/workflows/android.yml`
içindedir; özet:

```bash
cd apps/mobile
flutter pub get
flutter build appbundle --release --build-number=<versionCode> --build-name=<versionName> \
  --dart-define=API_URL=https://budgetbuddy.melisauyar.com \
  --dart-define=SUPABASE_URL=<URL> \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<PUBLISHABLE_KEY>
```

Google girişi ve fiş tarama ayarlarının `--dart-define` adları için workflow'a bak. Çıkan paket
yükleme anahtarıyla imzalanmadan Play'e yüklenemez.

## Her sürümden önce

1. Gerekli migration'lar üretimde mi? (`supabase migration list --linked`)
2. Web deploy edildi mi ve `/api/health` sağlıklı mı?
3. Önceki sürüm Play'den yüklü bir telefonda güncelleme ve giriş denendi mi?
4. `versionCode` bir önceki Play paketinden büyük mü? (workflow'u çalıştırırken gir.)

## Her sürümden sonra

Ekranı ya da mobilin kullandığı API'yi değiştiren her birleştirmeden sonra yeni bir Play paketi
yükle, ki web'deki değişiklik mobile de gelsin.

1. Paket Play'de yayına çıkınca `lib/mobile/app-version.ts` içindeki `MOBILE_LATEST_BUILD`
   değerini yeni `versionCode` yap ve web'i deploy et.
2. Eski sürümdeki telefonlar ana sayfada "Yeni sürüm hazır" kartını görür. Değeri paket
   yayına çıkmadan artırma, yoksa kullanıcıya henüz yüklenemeyen bir güncelleme söylenir.
3. Ayarlar > Uygulama sürümü, telefondaki sürümü gösterir.
4. Web ile mobil arasında kalan farkları `docs/web-mobile-parity.md` dosyasına yaz.
