import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';

/// One thing a puja needs, and how to find it in the shop.
class PlanItem {
  final String label;

  /// Matched against a product's name and category (lower case).
  final List<String> keywords;

  /// How many for a household of up to [perPeople] people; one more for
  /// each [perPeople] beyond that. 0 means the amount doesn't grow.
  final int base;
  final int perPeople;

  /// Nice to have rather than needed: starts unticked.
  final bool optional;

  const PlanItem(this.label, this.keywords,
      {this.base = 1, this.perPeople = 0, this.optional = false});

  int quantityFor(int people) =>
      perPeople == 0 ? base : base + ((people - 1) ~/ perPeople).clamp(0, 50);
}

/// An occasion the planner knows: what it is, and what it needs.
class PujaOccasion {
  final String id;
  final String name;
  final String description;
  final PujaGlyph glyph;
  final List<PlanItem> items;

  const PujaOccasion(
      {required this.id,
      required this.name,
      required this.description,
      required this.glyph,
      required this.items});

  /// The occasions, in the language in use.
  static List<PujaOccasion> get all => [
        PujaOccasion(
          id: 'daily',
          name: tr('Daily puja'),
          description: tr('Everyday worship at the home shrine.'),
          glyph: PujaGlyph.diya,
          items: [
            PlanItem(tr('Incense sticks'), _incense),
            PlanItem(tr('Diyo'), _diyo),
            PlanItem(tr('Fresh flowers'), _flowers),
            PlanItem(tr('Prasad'), _prasad, optional: true),
          ],
        ),
        PujaOccasion(
          id: 'satyanarayan',
          name: tr('Satyanarayan puja'),
          description: tr('Monthly or for a wish fulfilled, with the katha.'),
          glyph: PujaGlyph.kalash,
          items: [
            PlanItem(tr('Kalash'), _kalash),
            PlanItem(tr('Marigold garland'), _garland, perPeople: 4),
            PlanItem(tr('Diyo'), _diyo),
            PlanItem(tr('Incense sticks'), _incense),
            PlanItem(tr('Prasad'), _prasad, perPeople: 4),
            PlanItem(tr('Puja thali'), _thali, optional: true),
          ],
        ),
        PujaOccasion(
          id: 'griha-pravesh',
          name: tr('Griha Pravesh'),
          description: tr('Blessing a new home before moving in.'),
          glyph: PujaGlyph.temple,
          items: [
            PlanItem(tr('Kalash'), _kalash),
            PlanItem(tr('Ganesh murti'), _ganesh),
            PlanItem(tr('Marigold garland'), _garland, base: 2, perPeople: 4),
            PlanItem(tr('Diyo'), _diyo, base: 2),
            PlanItem(tr('Incense sticks'), _incense),
            PlanItem(tr('Prasad'), _prasad, perPeople: 3),
          ],
        ),
        PujaOccasion(
          id: 'laxmi',
          name: tr('Laxmi puja'),
          description: tr('Tihar evening: lights, flowers and sweets.'),
          glyph: PujaGlyph.lights,
          items: [
            PlanItem(tr('Laxmi puja kit'), ['laxmi', 'tihar']),
            PlanItem(tr('Diyo set'), _diyo, perPeople: 3),
            PlanItem(tr('Marigold garland'), _garland, perPeople: 3),
            PlanItem(tr('Sel roti'), ['sel roti', 'roti'], perPeople: 4),
            PlanItem(tr('Incense sticks'), _incense),
          ],
        ),
        PujaOccasion(
          id: 'dashain',
          name: tr('Ghatasthapana'),
          description: tr('The first day of Dashain: jamara and the kalash.'),
          glyph: PujaGlyph.jamara,
          items: [
            PlanItem(tr('Dashain puja kit'), ['dashain']),
            PlanItem(tr('Kalash'), _kalash),
            PlanItem(tr('Diyo'), _diyo),
            PlanItem(tr('Incense sticks'), _incense),
            PlanItem(tr('Fresh flowers'), _flowers, perPeople: 4),
          ],
        ),
        PujaOccasion(
          id: 'shivaratri',
          name: tr('Shivaratri'),
          description: tr("Mahadev's night: abhishek and a night of lamps."),
          glyph: PujaGlyph.trishul,
          items: [
            PlanItem(tr('Rudrabhishek kit'), ['rudrabhishek', 'shivaratri']),
            PlanItem(tr('Shiva lingam'), ['lingam', 'shiva'], optional: true),
            PlanItem(tr('Diyo'), _diyo, perPeople: 4),
            PlanItem(tr('Incense sticks'), _incense),
          ],
        ),
        PujaOccasion(
          id: 'teej',
          name: tr('Teej'),
          description: tr('Fasting and worship for Shiva and Parvati.'),
          glyph: PujaGlyph.bangles,
          items: [
            PlanItem(tr('Teej thali set'), ['teej', 'thali']),
            PlanItem(tr('Fresh flowers'), _flowers),
            PlanItem(tr('Diyo'), _diyo),
            PlanItem(tr('Incense sticks'), _incense),
          ],
        ),
        PujaOccasion(
          id: 'shraddha',
          name: tr('Shraddha'),
          description: tr('Remembering the ancestors.'),
          glyph: PujaGlyph.incense,
          items: [
            PlanItem(tr('Incense sticks'), _incense),
            PlanItem(tr('Diyo'), _diyo),
            PlanItem(tr('Fresh flowers'), _flowers),
            PlanItem(tr('Prasad'), _prasad, perPeople: 4),
          ],
        ),
      ];

  static const _incense = ['agarbatti', 'incense', 'dhoop'];
  static const _diyo = ['diyo', 'diya', 'batti'];
  static const _flowers = ['flower', 'marigold', 'lotus', 'sayapatri'];
  static const _garland = ['garland', 'mala', 'marigold'];
  static const _kalash = ['kalash'];
  static const _ganesh = ['ganesh'];
  static const _prasad = ['prasad', 'roti', 'laddu', 'panchamrit'];
  static const _thali = ['thali'];
}

/// A plan line matched to the cheapest product in stock, or none.
class PlanLine {
  final PlanItem item;
  final Product? product;
  final int quantity;

  const PlanLine(this.item, this.product, this.quantity);

  double get total => (product?.price ?? 0) * quantity;
}

/// Finds a product for each item: the cheapest in-stock match, each product
/// used once (so "Diyo" and "Diyo set" don't both pick the same lamp).
/// Quantities never exceed what is in stock.
List<PlanLine> planFor(
    PujaOccasion occasion, List<Product> products, int people) {
  final used = <String>{};
  final lines = <PlanLine>[];
  for (final item in occasion.items) {
    final candidates = [
      for (final p in products)
        if (p.isActive &&
            !p.isOutOfStock &&
            !used.contains(p.id) &&
            matchesKeywords(p, item.keywords))
          p,
    ]..sort((a, b) => a.price.compareTo(b.price));
    final pick = candidates.firstOrNull;
    if (pick != null) used.add(pick.id);
    final wanted = item.quantityFor(people);
    lines.add(PlanLine(
        item, pick, pick == null ? wanted : wanted.clamp(1, pick.stock)));
  }
  return lines;
}

/// Whether [p] (name, category or festival) mentions any of [keywords].
bool matchesKeywords(Product p, List<String> keywords) {
  final text = '${p.name} ${p.category} ${p.festivalTag}'.toLowerCase();
  // "agarbatti" contains "batti": a diyo search must not pick incense.
  if (keywords.contains('batti') && text.contains('agarbatti')) {
    return keywords.any((k) => k != 'batti' && text.contains(k));
  }
  return keywords.any(text.contains);
}
