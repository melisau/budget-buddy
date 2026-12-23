# Web ve mobil eşleşme listesi

Web (Next.js) ve mobil (Flutter, `apps/mobile`) aynı `/api/*` uçlarını kullanır, ama ekranlar
iki ayrı kodla yazılır. Bir ekranı ya da API'yi değiştiren her PR bu listeye bakar: değişiklik
mobilde de yapıldıysa satırı güncelle, yapılmadıysa farkı ve Linear kaydını yaz.

| Konu | Web | Mobil | Not |
| --- | --- | --- | --- |
| Ana sayfa nakit akışı grafiği: fiyat ekseni, haftada bir tarih | Var | Var (MB-45) | |
| Nakit akışı: dolgulu alan, günlük işlem sayısı çubukları (sağ eksen), tek büyük gün diğerlerini ezince sıkıştırılmış (log) tutar ekseni | Var | Var | Ölçek kuralı iki yerde aynı: `lib/finance/chart-scale.ts`, `apps/mobile/lib/features/chart_scale.dart`. `dailyFlow[].count` yeni alan |
| Grafikleri büyütme (Nakit akışı, Gelir ve gider, Harcama hızı): köşedeki düğme ya da grafikte iki parmağı açmak tam ekran açar; yakınlaştırma, kaydırma, seçilen noktanın tutarları ve neti | Var | Var | Telefonda ikisi de yan açılır: uygulama ekranı döndürür, web pencereyi yan çizer. Webde çift tıklama, fare tekerleği ve ok tuşları da çalışır. Kurallar iki yerde aynı: `lib/finance/chart-zoom.ts`, `apps/mobile/lib/features/chart_window.dart` |
| Ödeme hatırlatması: "Ödedim / Bu sefer ödemedim" ödeme gününden itibaren | Var (MB-44) | Var (MB-44) | |
| Geçmiş başlangıç tarihli ödeme: "Başlangıçtan beri ödendi" kutusu | Var (MB-43) | Var (MB-43) | |
| Yeni sürüm uyarısı | Yok (gerek yok) | Var (MB-46) | `lib/mobile/app-version.ts` |
| Hesapta "Bakiyeyi düzelt": kalan tutarı gir, fark Diğer giderler / Diğer gelir olur | Var (MB-47) | Var (MB-47) | `POST /api/accounts/{id}/adjust` |
| Hesapta "Para ekle" ve başlangıç bakiyesinin yerine geçtiğini söyleyen not | Var (MB-47) | Var (MB-47) | |
| Ana sayfa telefonda: koyu bakiye kartında aylık gelir, gider ve tasarruf; altında Bütçeler, Hedefler, Ödemeler, Analiz kısayolları; kategori çubukları | Var (telefon genişliğinde) | Var | Web'de hesap/para birimi filtresi ve grafikteki ay seçici yalnızca webde var |
| Telefonda üst çubuk: sayfa başlığı (Diğer sayfalarında geri oku), logo yok | Var (telefon genişliğinde) | Var | Bildirim zili yalnızca webde, başlığın sağında. Dil iki tarafta da Ayarlar'dan değişir; bilgisayarda başlıkta da durur |
| Telefonda alt menü: Material simgeler, seçili sayfada hap, ortada Ekle | Var (telefon genişliğinde) | Var | |
| Telefonda sayfanın ana "ekle" düğmesi sağ altta yüzen düğme (Hesap, Hedef, Bütçe ekle, Yeni liste; Aile Grubu'nda grup yokken Grup oluştur) | Var (telefon genişliğinde) | Var | |
| Aile Grubu: grup kartı (üyeler, Üye davet et, Grubu yönet), sonra ortak alışveriş listesi. Grup oluşturma, silme, ayrılma ve devir "Grubu yönet" altında | Var (telefon genişliğinde) | Var | Yüzen düğme webde "Aile işlemi ekle", mobilde "Ürün ekle"; izleyicide düğme yok. Webde ayrıca aile bakiyesi, harcamalar ve etkinlik kartları var |
| Düzenli Ödemeler: + Abonelik / + Fatura / kira / + Gelir kutuları | Var (telefon genişliğinde) | Var | "Nasıl çalışır?" yalnızca webde |
| İşlemler: her işlem ayrı kartta, yuvarlak ok simgesi | Var (telefon genişliğinde) | Var | Liste gün başlıklarıyla bölünür, alt satır "Kategori · hesap". CSV araçları yalnızca webde |
| AI Asistan: başlamış sohbette "Yeni konuşma", yanıt uygulama dilinde (Almanca dahil) | Var | Var | Eski konuşmaların listesi yalnızca webde |
| Diğer menüsü: Para, Plan, Aile ve Uygulama başlıkları, aynı adlar ve Material simgeler | Var (telefon genişliğinde) | Var | Kategori Kuralları webde İşlemler'in araçlarında, Gelir Planı Hedefler'de, Bildirimler zilde |
| Silme, gruptan ayrılma ve benzeri adımlar uygulamanın kendi penceresinde sorulur; hesap silmek için SİL yazılır | Var | Var | Webde `useConfirm` (`components/ui/use-confirm.tsx`) |
| Hesaplar: koyu toplam bakiye kartı, her hesapta türüne göre simge, sağda kalın bakiye, "⋮" menüsünde Para ekle, Bakiyeyi düzelt, Düzenle, Arşivle (onayla) | Var | Var | Bilgisayarda Para ekle ve Bakiyeyi düzelt kartın üstünde de durur |
| İşlemler filtreleri: tür, hesap, kategori, başlangıç ve bitiş tarihi | Var | Var | Web tam listeyi tarayıcıda süzer; mobil `GET /api/transactions?limit=…&type=&account=&category=&from=&to=` kullanır. Bu alanları bilmeyen eski sunucu onları yok sayar, bu yüzden önce web yayına alınır |
| Gelir ve gider okları: gelir ↙ (hesaba giren), gider ↗ (hesaptan çıkan) | Var | Var | Analiz'deki değişim yüzdesinin oku yön gösterir, bu kuralın dışında |
| AI Asistan: ilk soru öncesi örnek sorular | Var (telefon genişliğinde) | Var | Konuşma geçmişi yalnızca webde |
| Profil simgesi: baş harfler ve aynı 23 simge, marka renginde zemin | Var | Var | İki taraf da aynı çizimleri kullanır (`lib/profile/avatar-icons.ts`, `apps/mobile/lib/features/avatar_icons.dart`; test eşit olduklarını denetler). İlk altı dışındakiler `0041` migration'ı uygulanınca görünür |

MB-43, MB-44, MB-45 ve MB-47 satırları o PR'lar birleşince geçerli olur. Yeni bir fark bulduğunda en alta ekle. Fark kapandığında satırı silme, iki tarafı "Var" yap.
