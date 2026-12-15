import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/planner/planner_pages.dart';
import 'package:pooja_pasal/features/planner/puja_occasions.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// One part of a puja thali, and what in the shop can fill it.
class ThaliSlot {
  final String label;
  final List<String> keywords;
  const ThaliSlot(this.label, this.keywords);

  static const all = [
    ThaliSlot('Thali (plate)', ['thali', 'plate']),
    ThaliSlot('Diyo', ['diyo', 'diya', 'batti', 'lamp']),
    ThaliSlot('Bell', ['ghanti', 'bell']),
    ThaliSlot('Incense', ['agarbatti', 'incense', 'dhoop']),
    ThaliSlot('Kalash', ['kalash', 'kalas', 'lota']),
    ThaliSlot('Tika and sindoor', ['sindoor', 'abir', 'tika', 'kumkum']),
    ThaliSlot('Flowers', ['mala', 'marigold', 'flower', 'garland']),
  ];
}

/// In-stock choices for each slot, cheapest first. A product fills only the
/// first slot it matches, so a "thali set" isn't offered as a bell too.
Map<ThaliSlot, List<Product>> thaliOptions(List<Product> products) {
  final out = {for (final s in ThaliSlot.all) s: <Product>[]};
  for (final p in products) {
    if (!p.isActive || p.stock <= 0) continue;
    for (final slot in ThaliSlot.all) {
      if (matchesKeywords(p, slot.keywords)) {
        out[slot]!.add(p);
        break;
      }
    }
  }
  for (final list in out.values) {
    list.sort((a, b) => a.price.compareTo(b.price));
  }
  return out;
}

/// "Build your own thali": pick one of each part, see the total, add all.
class BuildThaliPage extends ConsumerStatefulWidget {
  const BuildThaliPage({super.key});

  @override
  ConsumerState<BuildThaliPage> createState() => _BuildThaliPageState();
}

class _BuildThaliPageState extends ConsumerState<BuildThaliPage> {
  final _picked = <ThaliSlot, Product>{};
  bool _adding = false;

  Future<void> _addAll() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null || _picked.isEmpty) return;
    setState(() => _adding = true);
    final cart = ref.read(cartControllerProvider.notifier);
    try {
      for (final product in _picked.values) {
        await cart.addToCart(uid, product);
      }
      if (!mounted) return;
      unawaited(HapticFeedback.mediumImpact());
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(tr('Added {0} items to your cart', [_picked.length])),
          persist: false,
          action: SnackBarAction(
              label: tr('View cart'),
              onPressed: () => context.push(RouteNames.cart)),
        ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final productsAsync = ref.watch(productsWhereProvider(plannerQuery));
    final total = _picked.values.fold<double>(0, (sum, p) => sum + p.price);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Build your own thali'))),
      bottomNavigationBar: _picked.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.page, AppSpace.sm, AppSpace.page, AppSpace.sm),
                child: ElevatedButton(
                  key: const ValueKey('thali-add'),
                  onPressed: _adding ? null : _addAll,
                  child: Text(tr('Add {0} items · Rs.{1}',
                      [_picked.length, amount(total)])),
                ),
              ),
            ),
      body: productsAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            title: tr('Could not load products'),
            error: e,
            onRetry: () => ref.invalidate(productsWhereProvider(plannerQuery))),
        data: (products) {
          final options = thaliOptions(products);
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
                child: Text(
                    tr('Pick one of each, or skip what you already have.'),
                    style: TextStyle(color: colors.muted)),
              ),
              for (final slot in ThaliSlot.all)
                if (options[slot]!.isNotEmpty) _slotRow(slot, options[slot]!),
            ],
          );
        },
      ),
    );
  }

  Widget _slotRow(ThaliSlot slot, List<Product> choices) {
    final colors = AppColors.of(context);
    final picked = _picked[slot];
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
            child: Row(children: [
              Expanded(
                child: Text(tr(slot.label),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              if (picked != null)
                Icon(Icons.check_circle_rounded,
                    color: colors.success, size: 20),
            ]),
          ),
          const SizedBox(height: AppSpace.sm),
          SizedBox(
            height: 176,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              itemCount: choices.length,
              separatorBuilder: (context, index) =>
                  const SizedBox(width: AppSpace.sm),
              itemBuilder: (context, i) {
                final p = choices[i];
                final selected = picked?.id == p.id;
                return SizedBox(
                  width: 128,
                  child: Material(
                    color: colors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      side: BorderSide(
                          color: selected ? colors.primary : colors.border,
                          width: selected ? 2 : 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: ValueKey('thali-${p.id}'),
                      onTap: () => setState(() =>
                          selected ? _picked.remove(slot) : _picked[slot] = p),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ProductImage(
                                url: p.image,
                                category: p.category,
                                name: p.name,
                                width: 128,
                                height: 96,
                                borderRadius: BorderRadius.zero),
                            Padding(
                              padding: const EdgeInsets.all(AppSpace.sm),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(p.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: AppText.small)),
                                    Text('Rs.${amount(p.price)}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                  ]),
                            ),
                          ]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
