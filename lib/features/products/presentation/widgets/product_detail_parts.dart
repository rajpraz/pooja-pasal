// Product page parts: stock chip, quantity stepper and photo zoom.
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';

/// "In stock", "Only 3 left" or "Out of stock" as a small coloured chip.
class StockChip extends StatelessWidget {
  final Product product;
  const StockChip({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final s = S.of(context);
    final (label, color) = product.stock <= 0
        ? (s.outOfStock, colors.error)
        : product.isLowStock
            ? (tr('Only {0} left', [product.stock]), colors.accentStrong)
            : (s.inStock, colors.success);
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm + 2, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(label,
          style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: AppText.small)),
    );
  }
}

/// − n + in one compact control.
class QtyStepper extends StatelessWidget {
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  const QtyStepper(
      {super.key,
      required this.value,
      required this.max,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, String tip, VoidCallback? onTap) => IconButton(
          onPressed: onTap,
          tooltip: tip,
          icon: Icon(icon, size: 18),
          style: IconButton.styleFrom(
              minimumSize: const Size(40, 48), padding: EdgeInsets.zero),
        );
    return Container(
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.of(context).border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, tr('Decrease quantity'),
              value > 1 ? () => onChanged(value - 1) : null),
          SizedBox(
            width: 24,
            child: Text('$value',
                key: const ValueKey('detail-qty'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: AppText.subtitle, fontWeight: FontWeight.w700)),
          ),
          btn(Icons.add_rounded, tr('Increase quantity'),
              value < max ? () => onChanged(value + 1) : null),
        ],
      ),
    );
  }
}

/// Photos full screen: pinch to zoom, swipe between them, tap to close.
class ZoomViewer extends StatefulWidget {
  final List<String> images;
  final int initial;
  const ZoomViewer({super.key, required this.images, required this.initial});

  @override
  State<ZoomViewer> createState() => ZoomViewerState();
}

class ZoomViewerState extends State<ZoomViewer> {
  late final _controller = PageController(initialPage: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.images.length,
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: CachedNetworkImage(
                    imageUrl: widget.images[i],
                    fit: BoxFit.contain,
                    placeholder: (_, __) => const CircularProgressIndicator(),
                    errorWidget: (_, __, ___) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 48),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: tr('Close'),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
