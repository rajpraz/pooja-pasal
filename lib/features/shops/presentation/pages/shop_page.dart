import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/whatsapp.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/kits/presentation/kit_providers.dart';
import 'package:pooja_pasal/features/kits/presentation/widgets/kit_card.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/features/shops/domain/shop.dart';
import 'package:pooja_pasal/features/shops/presentation/shop_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';
import 'package:pooja_pasal/shared/widgets/skeleton.dart';
import 'package:url_launcher/url_launcher.dart';

/// A pasal's own storefront: who they are, trust signals, their kits and
/// products. Every seller gets one, reachable from "Sold by".
class ShopPage extends ConsumerWidget {
  final String sellerId;

  const ShopPage({super.key, required this.sellerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopAsync = ref.watch(shopProvider(sellerId));
    return Scaffold(
      appBar: AppBar(title: Text(shopAsync.value?.shopName ?? tr('Shop'))),
      body: Refreshable(
          onRefresh: () async {
            ref.invalidate(shopProvider(sellerId));
          },
          child: shopAsync.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load the shop'),
                error: e,
                onRetry: () => ref.invalidate(shopProvider(sellerId))),
            data: (shop) => _ShopBody(shop: shop),
          )),
    );
  }
}

class _ShopBody extends ConsumerWidget {
  final Shop shop;

  const _ShopBody({required this.shop});

  Future<void> _call(BuildContext context) async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: shop.contactPhone))
        .catchError((_) => false);
    if (!ok && context.mounted) {
      await Clipboard.setData(ClipboardData(text: shop.contactPhone));
      if (context.mounted) showMessage(context, tr('Phone number copied'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kits = ref.watch(shopKitsProvider(shop.id)).value ?? const [];
    final productsAsync = ref.watch(shopProductsProvider(shop.id));
    final s = S.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            ProductImage(
                url: shop.logo,
                category: 'Pooja Kits',
                name: shop.shopName,
                width: 64,
                height: 64,
                borderRadius: BorderRadius.circular(AppRadius.xxl)),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(shop.shopName,
                      style: TextStyle(
                          fontSize: AppText.number,
                          fontWeight: FontWeight.bold,
                          color: AppColors.text)),
                  if (shop.tagline.isNotEmpty)
                    Text(shop.tagline,
                        style: TextStyle(color: AppColors.muted)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (shop.ratingCount > 0)
              _chip(
                  Icons.star,
                  s.reviewsCount(
                      s.digits(shop.ratingAverage.toStringAsFixed(1)),
                      shop.ratingCount)),
            _chip(
                Icons.inventory_2_outlined, s.productsCount(shop.productCount)),
            if (shop.deliveredOrders > 0)
              _chip(Icons.verified_outlined,
                  s.ordersDelivered(shop.deliveredOrders)),
            _chip(
                Icons.local_shipping_outlined,
                [
                  '${s.delivery}: ${shop.deliveryFee == 0 ? s.deliveryFree : s.money(shop.deliveryFee)}',
                  if (shop.deliveryFee > 0 && shop.freeDeliveryThreshold > 0)
                    s.freeDeliveryAbove(s.money(shop.freeDeliveryThreshold)),
                ].join(' · ')),
            if (shop.offersPickup)
              _chip(Icons.shopping_bag_outlined, s.offersPickup),
            if (shop.deliveryAreas.isNotEmpty)
              _chip(
                  Icons.map_outlined,
                  tr('Delivers to {0}',
                      [shop.deliveryAreas.map(tr).join(', ')])),
          ],
        ),
        if (shop.location.isNotEmpty ||
            shop.openingHours.isNotEmpty ||
            shop.contactPhone.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                if (shop.location.isNotEmpty)
                  ListTile(
                      dense: true,
                      leading: const Icon(Icons.place_outlined),
                      title: Text(shop.location)),
                if (shop.openingHours.isNotEmpty)
                  ListTile(
                      dense: true,
                      leading: const Icon(Icons.schedule_outlined),
                      title: Text(shop.openingHours)),
                if (shop.contactPhone.isNotEmpty)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.call_outlined),
                    title: Text(shop.contactPhone),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _call(context),
                  ),
                if (whatsAppUri(shop.contactPhone) != null)
                  ListTile(
                    key: const ValueKey('shop-whatsapp'),
                    dense: true,
                    leading:
                        Icon(Icons.chat_outlined, color: AppColors.success),
                    title: Text(tr('Chat on WhatsApp')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => launchUrl(
                        whatsAppUri(shop.contactPhone,
                            message: tr(
                                'Namaste! I have a question about {0} on Pooja Pasal.',
                                [shop.shopName]))!,
                        mode: LaunchMode.externalApplication),
                  ),
              ],
            ),
          ),
        ],
        if (shop.about.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Text(shop.about,
              style: TextStyle(color: AppColors.text, height: 1.4)),
        ],
        if (kits.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xl),
          _heading(s.poojaKits),
          const SizedBox(height: AppSpace.sm),
          KitRow(kits: kits),
        ],
        const SizedBox(height: AppSpace.xl),
        _heading(s.products),
        const SizedBox(height: AppSpace.sm),
        productsAsync.when(
          loading: () => const SkeletonGrid(),
          error: (e, _) => ErrorView(
              title: tr('Could not load products'),
              error: e,
              onRetry: () => ref.invalidate(shopProductsProvider(shop.id)),
              compact: true),
          data: (products) => products.isEmpty
              ? Text(tr('No products on sale right now.'),
                  style: TextStyle(color: AppColors.muted))
              : GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: ProductGridDelegate.of(context),
                  itemCount: products.length,
                  itemBuilder: (context, i) =>
                      ProductCard(product: products[i]),
                ),
        ),
      ],
    );
  }

  Widget _heading(String text) => Text(text,
      style: TextStyle(
          fontFamily: AppText.headingFamily,
          fontFamilyFallback: AppText.headingFallback,
          fontSize: AppText.title,
          fontWeight: FontWeight.w800,
          color: AppColors.text));

  Widget _chip(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(AppRadius.xl)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: AppColors.accent),
          const SizedBox(width: AppSpace.xs),
          Flexible(
              child: Text(label,
                  style: TextStyle(
                      fontSize: AppText.small, color: AppColors.text))),
        ]),
      );
}
