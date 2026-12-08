import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/features/kits/domain/pooja_kit.dart';

void main() {
  final kit = PoojaKit.fromJson({
    'id': 'k1',
    'name': 'Laxmi Puja Samagri',
    'items': [
      {
        'productId': 'a',
        'name': 'Diyo',
        'price': 50,
        'qty': 2,
        'isAvailable': true,
        'image': ''
      },
      {
        'productId': 'b',
        'name': 'Dhoop',
        'price': 100,
        'qty': 1,
        'isAvailable': false,
        'image': 'dhoop.jpg'
      },
      {
        'productId': 'c',
        'name': 'Mala',
        'price': 250,
        'qty': 1,
        'isAvailable': true,
        'image': 'mala.jpg'
      },
    ],
  });

  test('prices only items that can be bought', () {
    expect(kit.availablePrice, 350);
    expect(kit.priceOf({'a'}), 100);
    expect(kit.priceOf({'b', 'c'}), 250, reason: 'sold-out b is skipped');
    expect(kit.priceOf({}), 0);
  });

  test('falls back to the first item image for the cover', () {
    expect(kit.coverImage, 'dhoop.jpg');
  });

  test('round-trips to the seller API body', () {
    final body = kit.toJson();
    expect(body['image'], isNull);
    expect((body['items'] as List).first,
        {'productId': 'a', 'qty': 2, 'note': ''});
  });

  test('summarises what the cart got', () {
    final r = KitCartResult.fromJson({
      'added': [
        {'name': 'Diyo', 'limitedByStock': false},
        {'name': 'Ghee', 'limitedByStock': true},
      ],
      'skipped': [
        {'name': 'Dhoop', 'reason': 'out-of-stock'}
      ],
    });
    expect(r.summary,
        'Added 2 items to cart · Dhoop out of stock · only limited stock of Ghee');
  });
}
