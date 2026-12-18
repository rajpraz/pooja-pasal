import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';

/// Gives its [Skeleton] children one shared gentle pulse. With the phone's
/// "reduce motion" setting on, they stay still.
class SkeletonPulse extends StatefulWidget {
  final Widget child;

  const SkeletonPulse({super.key, required this.child});

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween<double>(begin: 0.45, end: 1).animate(
            CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
        child: widget.child,
      );
}

/// A grey placeholder shape where content is about to appear.
class Skeleton extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const Skeleton({super.key, this.width, this.height = 14, this.radius = 8});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
            color: AppColors.of(context).border,
            borderRadius: BorderRadius.circular(radius)),
      );
}

/// Product-card shaped placeholders, in the same grid as the real cards so
/// nothing jumps when they load.
class SkeletonGrid extends StatelessWidget {
  final int count;

  const SkeletonGrid({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SkeletonPulse(
      child: GridView.builder(
        key: const ValueKey('skeleton-grid'),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: count,
        gridDelegate: ProductGridDelegate.of(context),
        itemBuilder: (context, _) => Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: colors.border),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Skeleton(height: double.infinity, radius: 12)),
              SizedBox(height: AppSpace.sm),
              Skeleton(width: 110),
              SizedBox(height: AppSpace.sm),
              Skeleton(width: 70, height: 11),
              SizedBox(height: AppSpace.sm),
              Skeleton(width: 60, height: 16),
              SizedBox(height: AppSpace.sm),
            ],
          ),
        ),
      ),
    );
  }
}

/// A list of row-shaped placeholders (image, two lines of text).
class SkeletonList extends StatelessWidget {
  final int count;

  const SkeletonList({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) {
    return SkeletonPulse(
      child: Column(
        key: const ValueKey('skeleton-list'),
        children: [
          for (var i = 0; i < count; i++)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(children: [
                Skeleton(width: 56, height: 56, radius: 12),
                SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Skeleton(width: 180),
                      SizedBox(height: AppSpace.sm),
                      Skeleton(width: 110, height: 11),
                    ],
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}
