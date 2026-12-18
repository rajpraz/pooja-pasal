import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/kits/domain/pooja_kit.dart';

/// Kit teaser: cover, name, ritual, item count and today's price.
class KitCard extends StatelessWidget {
  final PoojaKit kit;
  final double width;

  const KitCard({super.key, required this.kit, this.width = 220});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final available = kit.availableItems.length;
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(RouteNames.kitDetailPath(kit.id)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProductImage(
                        url: kit.coverImage,
                        category: 'Pooja Kits',
                        name: kit.name,
                        borderRadius: BorderRadius.zero),
                    if (kit.festivalTag.isNotEmpty)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: AppColors.accentStrong,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.xl)),
                          child: Text(kit.festivalTag,
                              style: TextStyle(
                                  color: AppColors.onAccent,
                                  fontSize: AppText.micro,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ),
                    if (kit.hasDiscount)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          key: const ValueKey('kit-discount-badge'),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: AppColors.success,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.xl)),
                          child: Text('-${s.digits(kit.discountPercent)}%',
                              semanticsLabel: tr(
                                  '{0}% off', [s.digits(kit.discountPercent)]),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: AppText.micro,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kit.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.text)),
                    Text(
                        [
                          if (kit.ritual.isNotEmpty) kit.ritual,
                          s.itemsCount(kit.items.length),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppText.small, color: AppColors.muted)),
                    const SizedBox(height: AppSpace.xs),
                    Row(children: [
                      Flexible(
                        child: Text(
                            available == 0
                                ? s.kitUnavailable
                                : s.fromPrice(s.money(kit.discountedPrice(
                                    kit.availablePrice, available))),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: available == 0
                                    ? AppColors.error
                                    : AppColors.primary)),
                      ),
                      // What it would cost without the kit discount.
                      if (available > 0 && kit.earnsDiscount(available)) ...[
                        const SizedBox(width: AppSpace.sm),
                        Text(s.money(kit.availablePrice),
                            key: const ValueKey('kit-struck-price'),
                            style: TextStyle(
                                fontSize: AppText.caption,
                                color: AppColors.muted,
                                decoration: TextDecoration.lineThrough)),
                      ],
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal row of kit cards (home, shop page). Hidden when empty.
class KitRow extends StatelessWidget {
  final List<PoojaKit> kits;

  const KitRow({super.key, required this.kits});

  @override
  Widget build(BuildContext context) {
    if (kits.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 230,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: kits.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpace.md),
        itemBuilder: (context, i) => KitCard(kit: kits[i]),
      ),
    );
  }
}
