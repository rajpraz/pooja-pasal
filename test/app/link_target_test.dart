import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/router/route_guards.dart';

void main() {
  test('shared links open shop pages only', () {
    expect(linkTarget('/products/p1'), '/products/p1');
    expect(linkTarget('poojapasal://app/products/p1'), '/products/p1');
    expect(linkTarget('/festivals/Tihar'), '/festivals/Tihar');
    expect(linkTarget('/shops/s1'), '/shops/s1');
    for (final blocked in [
      '/admin/users',
      '/profile',
      '/products/',
      '/products/p1/edit',
      '/seller/products/new',
      null,
    ]) {
      expect(linkTarget(blocked), isNull, reason: '$blocked');
    }
  });
}
