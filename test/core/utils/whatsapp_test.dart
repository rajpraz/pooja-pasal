import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/core/utils/whatsapp.dart';

void main() {
  test('Nepali numbers get the country code', () {
    expect(whatsAppUri('9800000000').toString(), 'https://wa.me/9779800000000');
    expect(whatsAppUri('+977 980-000-0000').toString(),
        'https://wa.me/9779800000000');
    expect(whatsAppUri('00977 9800000000').toString(),
        'https://wa.me/9779800000000');
  });

  test('the message is typed in, encoded', () {
    expect(whatsAppUri('9800000000', message: 'Namaste & hi').toString(),
        'https://wa.me/9779800000000?text=Namaste+%26+hi');
  });

  test('not a phone number: no link', () {
    expect(whatsAppUri(''), isNull);
    expect(whatsAppUri('01-4412'), isNull);
  });
}
