import 'package:pooja_pasal/features/products/domain/entities/product.dart';

/// What a product card already knows, handed to the product page so it opens
/// complete at once (no loading screen) while the fresh copy is fetched, and
/// so the photo can glide from the card into place ([heroTag]).
class ProductPreview {
  final Product product;
  final String heroTag;

  const ProductPreview({required this.product, required this.heroTag});
}
