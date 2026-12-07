import 'package:budgetbuddy/features/assistant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('plainReply removes Markdown marks', () {
    expect(
      plainReply('### Özet\n**Market:** 6.464 TRY\n* Kahve'),
      'Özet\nMarket: 6.464 TRY\n- Kahve',
    );
  });

  test('plainReply unfolds a table squeezed onto one line', () {
    expect(
      plainReply(
        'Harcamaların: | Kategori | Toplam | |----------|-------| | **Market** | 6464 | | Kafe | 1934 |',
      ),
      'Harcamaların:\nKategori · Toplam\nMarket · 6464\nKafe · 1934',
    );
  });
}
