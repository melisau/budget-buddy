import 'package:budgetbuddy/core/links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only web addresses are opened', () {
    expect(webLink('https://www.trendyol.com/x?y=1')?.host, 'www.trendyol.com');
    expect(webLink(' http://a.co '), isNotNull);
    for (final bad in [
      '',
      'trendyol.com',
      'tel:123',
      'file:///etc',
      'javascript:alert(1)',
      'intent://x',
      'https://',
    ]) {
      expect(webLink(bad), isNull, reason: bad);
    }
  });

  test('the WhatsApp message is encoded', () {
    final uri = whatsAppLink('https://a.co/w/x y&z=ş');
    expect(uri.host, 'wa.me');
    expect(uri.queryParameters, {'text': 'https://a.co/w/x y&z=ş'});
  });
}
