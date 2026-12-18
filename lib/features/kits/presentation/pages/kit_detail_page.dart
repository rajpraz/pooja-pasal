import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/kits/domain/pooja_kit.dart';
import 'package:pooja_pasal/features/kits/presentation/kit_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// A ritual's samagri checklist. Everything available starts ticked; the
/// buyer unticks what they already have at home and adds the rest to the
/// cart in one go.
class KitDetailPage extends ConsumerStatefulWidget {
  final String kitId;

  const KitDetailPage({super.key, required this.kitId});

  @override
  ConsumerState<KitDetailPage> createState() => _KitDetailPageState();
}

class _KitDetailPageState extends ConsumerState<KitDetailPage> {
  /// Product ids the buyer unticked ("already have it"). Tracking what was
  /// removed (not what is ticked) keeps the choice right when the kit
  /// refreshes, e.g. an item coming back into stock starts ticked.
  final _unticked = <String>{};
  bool _adding = false;

  Set<String> _selected(PoojaKit kit) => {
        for (final item in kit.availableItems)
          if (!_unticked.contains(item.productId)) item.productId
      };

  Future<void> _addToCart(PoojaKit kit) async {
    final selected = _selected(kit);
    if (selected.isEmpty) return;
    setState(() => _adding = true);
    try {
      final result = await ref
          .read(kitDataSourceProvider)
          .addToCart(kit.id, productIds: selected);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(result.summary),
          // Leaves after a few seconds even with its button (Flutter keeps
          // snackbars with an action up until dismissed by default).
          persist: false,
          action: SnackBarAction(
              label: S.of(context).viewCart,
              onPressed: () => context.push(RouteNames.cart)),
        ));
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kitAsync = ref.watch(kitProvider(widget.kitId));
    return Scaffold(
      appBar: AppBar(title: Text(S.of(context).poojaKits)),
      body: Refreshable(
          onRefresh: () => ref.refresh(kitProvider(widget.kitId).future),
          child: kitAsync.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load this kit'),
                error: e,
                onRetry: () => ref.invalidate(kitProvider(widget.kitId))),
            data: _body,
          )),
      bottomNavigationBar:
          kitAsync.value == null ? null : _bar(kitAsync.value!),
    );
  }

  Widget _body(PoojaKit kit) {
    final s = S.of(context);
    final selected = _selected(kit);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: SizedBox(
            height: 170,
            child: ProductImage(
                url: kit.coverImage,
                category: 'Pooja Kits',
                name: kit.name,
                borderRadius: BorderRadius.zero,
                iconScale: 0.25),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Text(kit.name,
            style: TextStyle(
                fontFamily: AppText.headingFamily,
                fontFamilyFallback: AppText.headingFallback,
                fontSize: AppText.headline,
                fontWeight: FontWeight.bold,
                color: AppColors.text)),
        if (kit.ritual.isNotEmpty || kit.festivalTag.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
                [kit.ritual, kit.festivalTag]
                    .where((s) => s.isNotEmpty)
                    .join(' · '),
                style: TextStyle(
                    color: AppColors.accentStrong,
                    fontWeight: FontWeight.w600)),
          ),
        if (kit.sellerName.isNotEmpty)
          InkWell(
            onTap: () => context.push(RouteNames.shopPath(kit.sellerId)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Icon(Icons.storefront_outlined,
                    size: 14, color: AppColors.muted),
                const SizedBox(width: AppSpace.xs),
                Text(s.preparedBy(kit.sellerName),
                    style: TextStyle(
                        fontSize: AppText.small, color: AppColors.muted)),
              ]),
            ),
          ),
        if (kit.description.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Text(kit.description,
              style: TextStyle(color: AppColors.muted, height: 1.4)),
        ],
        if (kit.hasDiscount) ...[
          const SizedBox(height: AppSpace.md),
          _discountBanner(kit, selected.length, s),
        ],
        const SizedBox(height: AppSpace.lg),
        Row(
          children: [
            Expanded(
              child: Text(s.samagriChecklist,
                  style: TextStyle(
                      fontSize: AppText.subtitle,
                      fontWeight: FontWeight.bold,
                      color: AppColors.text)),
            ),
            Text(s.selectedCount(selected.length, kit.items.length),
                style:
                    TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          ],
        ),
        Text(s.untickHint,
            style: TextStyle(fontSize: AppText.small, color: AppColors.muted)),
        const SizedBox(height: AppSpace.sm),
        for (final item in kit.items) _itemTile(item, selected),
      ],
    );
  }

  /// "Save 10% when you take 3 or more" / "Tick 1 more" / "applied".
  Widget _discountBanner(PoojaKit kit, int ticked, S s) {
    final earned = kit.earnsDiscount(ticked);
    final more = kit.discountMinItems - ticked;
    final text = earned
        ? s.bundleUnlocked(kit.discountPercent)
        : ticked == 0
            ? s.bundleOffer(kit.discountPercent, kit.discountMinItems)
            : s.bundleMore(more, kit.discountPercent);
    final color = earned ? AppColors.success : AppColors.accent;
    return Container(
      key: const ValueKey('kit-discount-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(children: [
        Icon(earned ? Icons.check_circle : Icons.local_offer_outlined,
            color: color, size: 20),
        const SizedBox(width: AppSpace.sm),
        Expanded(
            child: Text(text,
                style: TextStyle(color: color, fontWeight: FontWeight.w600))),
      ]),
    );
  }

  Widget _itemTile(PoojaKitItem item, Set<String> selected) {
    final s = S.of(context);
    final ticked = selected.contains(item.productId);
    final subtitle = [
      '${s.digits(item.qty)} × ${s.money(item.price)}',
      if (item.note.isNotEmpty) item.note,
      if (!item.isAvailable) s.outOfStock,
      if (item.isAvailable && item.stock < item.qty)
        tr('Only {0} left', [item.stock]),
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: CheckboxListTile(
        key: ValueKey('kit-item-${item.productId}'),
        value: ticked,
        onChanged: item.isAvailable
            ? (v) => setState(() => v == true
                ? _unticked.remove(item.productId)
                : _unticked.add(item.productId))
            : null,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(item.name,
            style: TextStyle(
                decoration:
                    item.isAvailable ? null : TextDecoration.lineThrough)),
        subtitle: Text(subtitle,
            style: TextStyle(
                fontSize: AppText.small,
                color: item.isAvailable ? AppColors.muted : AppColors.error)),
        secondary: GestureDetector(
          onTap: () =>
              context.push(RouteNames.productDetailPath(item.productId)),
          child: ProductImage(
              url: item.image,
              name: item.name,
              width: 44,
              height: 44,
              borderRadius: BorderRadius.circular(AppRadius.sm)),
        ),
      ),
    );
  }

  Widget _bar(PoojaKit kit) {
    final s = S.of(context);
    final selected = _selected(kit);
    final gross = kit.priceOf(selected);
    final total = kit.discountedPrice(gross, selected.length);
    final saved = gross - total;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // The saving, spelled out where the buyer decides.
          if (saved > 0 && selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                key: const ValueKey('kit-saving'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(s.money(gross),
                      style: TextStyle(
                          color: AppColors.muted,
                          decoration: TextDecoration.lineThrough)),
                  const SizedBox(width: AppSpace.sm),
                  Text(tr('You save {0}', [s.money(saved)]),
                      style: TextStyle(
                          color: AppColors.success,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              key: const Key('kit-add-to-cart'),
              onPressed:
                  selected.isEmpty || _adding ? null : () => _addToCart(kit),
              child: Text(
                selected.isEmpty
                    ? (kit.availableItems.isEmpty
                        ? s.kitUnavailable
                        : s.selectItemsToAdd)
                    : s.addItems(selected.length, s.money(total)),
                style: const TextStyle(
                    fontFamily: AppText.headingFamily,
                    fontFamilyFallback: AppText.headingFallback,
                    fontSize: AppText.subtitle,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
