# Web ve mobil eşleşme listesi

Web (Next.js) ve mobil (Flutter, `apps/mobile`) aynı `/api/*` uçlarını kullanır, ama ekranlar
iki ayrı kodla yazılır. Bir ekranı ya da API'yi değiştiren her PR bu listeye bakar: değişiklik
mobilde de yapıldıysa satırı güncelle, yapılmadıysa farkı ve Linear kaydını yaz.

| Konu | Web | Mobil | Not |
| --- | --- | --- | --- |
| Ana sayfa nakit akışı grafiği: fiyat ekseni, haftada bir tarih | Var | Var (MB-45) | |
| Nakit akışı: dolgulu alan, günlük işlem sayısı çubukları (sağ eksen), tek büyük gün diğerlerini ezince sıkıştırılmış (log) tutar ekseni | Var | Var | Ölçek kuralı iki yerde aynı: `lib/finance/chart-scale.ts`, `apps/mobile/lib/features/chart_scale.dart`. `dailyFlow[].count` yeni alan |
| Ödeme hatırlatması: "Ödedim / Bu sefer ödemedim" ödeme gününden itibaren | Var (MB-44) | Var (MB-44) | |
| Geçmiş başlangıç tarihli ödeme: "Başlangıçtan beri ödendi" kutusu | Var (MB-43) | Var (MB-43) | |
| Yeni sürüm uyarısı | Yok (gerek yok) | Var (MB-46) | `lib/mobile/app-version.ts` |
| Hesapta "Bakiyeyi düzelt": kalan tutarı gir, fark Diğer giderler / Diğer gelir olur | Var (MB-47) | Var (MB-47) | `POST /api/accounts/{id}/adjust` |
| Hesapta "Para ekle" ve başlangıç bakiyesinin yerine geçtiğini söyleyen not | Var (MB-47) | Var (MB-47) | |
| Ana sayfa telefonda: koyu bakiye kartında aylık gelir, gider ve tasarruf; altında Bütçeler, Hedefler, Ödemeler, Analiz kısayolları; kategori çubukları | Var (telefon genişliğinde) | Var | Web'de hesap/para birimi filtresi ve grafikteki ay seçici yalnızca webde var |
| Telefonda üst çubuk: sayfa başlığı (Diğer sayfalarında geri oku), logo yok | Var (telefon genişliğinde) | Var | Bildirim zili ve dil seçici yalnızca webde, başlığın sağında |
| Telefonda alt menü: Material simgeler, seçili sayfada hap, ortada Ekle | Var (telefon genişliğinde) | Var | |
| Telefonda sayfanın ana "ekle" düğmesi sağ altta yüzen düğme (Hesap, Hedef, Bütçe ekle, Yeni liste, Grup oluştur) | Var (telefon genişliğinde) | Var | |
| Aile Grubu: grup kartı (üyeler, Üye davet et), sonra ortak alışveriş listesi | Var (telefon genişliğinde) | Var | Webde ayrıca aile bakiyesi, harcamalar ve etkinlik kartları var |
| Düzenli Ödemeler: + Abonelik / + Fatura / kira / + Gelir kutuları | Var (telefon genişliğinde) | Var | "Nasıl çalışır?" yalnızca webde |
| İşlemler: her işlem ayrı kartta, yuvarlak ok simgesi, "Kategori · tarih" | Var (telefon genişliğinde) | Var | Filtreler ve CSV araçları yalnızca webde |
| AI Asistan: ilk soru öncesi örnek sorular | Var (telefon genişliğinde) | Var | Konuşma geçmişi yalnızca webde |
| Profil simgesi: aynı simgeler (kedi, köpek, çiçek, güneş, dağ), marka renginde zemin, ad ve soyadın baş harfleri | Var | Var | Material Icons'ta köpek olmadığı için köpek, iki tarafta da Material Design Icons'ın "dog" çizimiyle aynı yoldan çiziliyor |

MB-43, MB-44, MB-45 ve MB-47 satırları o PR'lar birleşince geçerli olur. Yeni bir fark bulduğunda en alta ekle. Fark kapandığında satırı silme, iki tarafı "Var" yap.
