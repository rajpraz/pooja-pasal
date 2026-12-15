import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';

void main() {
  PujaGlyph iconFor(String category, [String name = '']) =>
      CategoryVisual.of(category, hint: name).glyph;

  test('the real category decides when it is known', () {
    expect(iconFor('Incense', 'Himalayan Dhoop Sticks'), PujaGlyph.incense);
    expect(iconFor('Pooja Kits', 'Tihar Laxmi Pooja Kit'), PujaGlyph.thali);
    expect(iconFor('Brass Items', 'Brass Panas Batti'), PujaGlyph.kalash);
    expect(iconFor('Diyas'), PujaGlyph.diya);
  });

  test('name keywords are the fallback for lines without a category', () {
    expect(iconFor('', 'Sandalwood Agarbatti (100 sticks)'), PujaGlyph.incense,
        reason: '"agarbatti" is incense, not a "batti" lamp');
    expect(iconFor('', 'Clay Diyo Set (12 pcs)'), PujaGlyph.diya);
    expect(iconFor('', 'Marigold Garland'), PujaGlyph.marigold);
    expect(iconFor('', 'Ganesh Murti (Brass, 4 inch)'), PujaGlyph.murti);
    expect(iconFor('', 'Something else'), PujaGlyph.bell);
  });

  test('each festival has its own drawing, in either language', () {
    expect(PujaGlyph.forFestival('Dashain'), PujaGlyph.jamara);
    expect(PujaGlyph.forFestival('दशैं'), PujaGlyph.jamara);
    expect(PujaGlyph.forFestival('Tihar'), PujaGlyph.lights);
    expect(PujaGlyph.forFestival('Maha Shivaratri'), PujaGlyph.trishul);
    expect(PujaGlyph.forFestival('महाशिवरात्रि'), PujaGlyph.trishul);
    expect(PujaGlyph.forFestival('Teej'), PujaGlyph.bangles);
    expect(PujaGlyph.forFestival('Maghe Sankranti'), PujaGlyph.sunRiver);
    expect(PujaGlyph.forFestival('Nepali New Year 2084'), PujaGlyph.himal);
    expect(PujaGlyph.forFestival('Indra Jatra'), PujaGlyph.temple,
        reason: 'one an admin adds later still gets a drawing');
  });

  testWidgets('every drawing paints at small and large sizes', (tester) async {
    for (final glyph in PujaGlyph.values) {
      await tester.pumpWidget(Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        PujaGlyphView.onColour(glyph, size: 20),
        PujaGlyphView.onColour(glyph, size: 120),
      ])));
      expect(tester.takeException(), isNull, reason: glyph.name);
    }
  });
}
