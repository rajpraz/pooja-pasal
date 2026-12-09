import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';

/// WCAG contrast ratio between two colours.
double contrast(Color a, Color b) {
  double lum(Color c) {
    double ch(double v) =>
        v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4) as double;
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }

  final x = lum(a) + 0.05, y = lum(b) + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  // 4.5 is the usual minimum for small text.
  for (final entry
      in {'light': AppPalette.light, 'dark': AppPalette.dark}.entries) {
    final p = entry.value;
    group('${entry.key} palette is readable', () {
      test('button text on the button fill', () {
        expect(contrast(p.onAccent, p.accentStrong), greaterThanOrEqualTo(4.5));
      });
      test('saffron text on page, card and tint', () {
        for (final bg in [p.background, p.surface, p.card]) {
          expect(contrast(p.accentStrong, bg), greaterThanOrEqualTo(4.5));
        }
      });
      test('muted text on page, card and tint', () {
        for (final bg in [p.background, p.surface, p.card]) {
          expect(contrast(p.muted, bg), greaterThanOrEqualTo(4.5));
        }
      });
      test('body text and headings', () {
        expect(contrast(p.text, p.background), greaterThanOrEqualTo(7));
        expect(contrast(p.primary, p.background), greaterThanOrEqualTo(4.5));
      });
    });
  }
}
