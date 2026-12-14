# Web ve mobil eşleşme listesi

Web (Next.js) ve mobil (Flutter, `apps/mobile`) aynı `/api/*` uçlarını kullanır, ama ekranlar
iki ayrı kodla yazılır. Bir ekranı ya da API'yi değiştiren her PR bu listeye bakar: değişiklik
mobilde de yapıldıysa satırı güncelle, yapılmadıysa farkı ve Linear kaydını yaz.

| Konu | Web | Mobil | Not |
| --- | --- | --- | --- |
| Ana sayfa nakit akışı grafiği: fiyat ekseni, haftada bir tarih | Var | Var (MB-45) | |
| Ödeme hatırlatması: "Ödedim / Bu sefer ödemedim" ödeme gününden itibaren | Var (MB-44) | Var (MB-44) | |
| Geçmiş başlangıç tarihli ödeme: "Başlangıçtan beri ödendi" kutusu | Var (MB-43) | Var (MB-43) | |
| Yeni sürüm uyarısı | Yok (gerek yok) | Var (MB-46) | `lib/mobile/app-version.ts` |

MB-43, MB-44 ve MB-45 satırları o PR'lar birleşince geçerli olur. Yeni bir fark bulduğunda en alta ekle. Fark kapandığında satırı silme, iki tarafı "Var" yap.
