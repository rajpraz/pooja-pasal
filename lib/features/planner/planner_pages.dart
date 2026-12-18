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
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/planner/puja_guide_page.dart';
import 'package:pooja_pasal/features/planner/puja_occasions.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Everything on sale, for matching a plan (one request; the planner only
/// needs names, categories, prices and stock).
const plannerQuery = (category: null, festival: null, exclude: null, max: 300);

/// "What puja are you doing?": the occasions the planner knows.
class PujaPlannerPage extends StatelessWidget {
  const PujaPlannerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final occasions = PujaOccasion.all;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(title: Text(tr('Plan a puja'))),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.page),
        children: [
          Text(
              tr('Pick the occasion and we will list everything you need from the shop.'),
              style: TextStyle(color: colors.muted, height: 1.4)),
          const SizedBox(height: AppSpace.lg),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.md),
            child: Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('planner-build-thali'),
                  onPressed: () => context.push(RouteNames.buildThali),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: Text(tr('Build your own thali')),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('planner-puja-dates'),
                  onPressed: () => context.push(RouteNames.pujaDates),
                  icon: const Icon(Icons.event_note_outlined, size: 18),
                  label: Text(tr('Family dates')),
                ),
              ),
            ]),
          ),
          for (final o in occasions)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.md),
              child: Material(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('occasion-${o.id}'),
                  onTap: () => context.push(RouteNames.plannerPath(o.id)),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpace.md),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: colors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.brand,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: PujaGlyphView.onColour(o.glyph, size: 40),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(o.name,
                                  style: AppText.heading(AppText.subtitle,
                                      color: colors.text)),
                              const SizedBox(height: AppSpace.xxs),
                              Text(o.description,
                                  style: TextStyle(
                                      fontSize: AppText.small,
                                      color: colors.muted)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: colors.muted),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One occasion: how many people, what to get, and one tap into the cart.
class PujaPlanPage extends ConsumerStatefulWidget {
  final String occasionId;
  const PujaPlanPage({super.key, required this.occasionId});

  @override
  ConsumerState<PujaPlanPage> createState() => _PujaPlanPageState();
}

class _PujaPlanPageState extends ConsumerState<PujaPlanPage> {
  int _people = 4;

  /// Lines the buyer unticked (they have it already, or don't want it).
  Set<int>? _skipped;
  bool _adding = false;

  Future<void> _addAll(List<PlanLine> lines) async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    setState(() => _adding = true);
    final cart = ref.read(cartControllerProvider.notifier);
    var added = 0;
    try {
      for (final (i, line) in lines.indexed) {
        final product = line.product;
        if (product == null || _skipped!.contains(i)) continue;
        await cart.addToCart(uid, product, qty: line.quantity);
        added++;
      }
      if (!mounted) return;
      unawaited(HapticFeedback.mediumImpact());
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(tr('Added {0} items to your cart', [added])),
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
    final occasion =
        PujaOccasion.all.where((o) => o.id == widget.occasionId).firstOrNull;
    if (occasion == null) {
      return Scaffold(
          appBar: AppBar(),
          body: Center(child: Text(tr('This plan is not available.'))));
    }
    _skipped ??= {
      for (final (i, item) in occasion.items.indexed)
        if (item.optional) i,
    };
    final productsAsync = ref.watch(productsWhereProvider(plannerQuery));

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(title: Text(occasion.name), actions: [
        if (pujaGuideSteps.containsKey(occasion.id))
          TextButton.icon(
            key: const ValueKey('plan-guide'),
            onPressed: () =>
                context.push(RouteNames.pujaGuidePath(occasion.id)),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: Text(tr('How to')),
          ),
      ]),
      body: productsAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            title: tr('Could not load the shop'),
            error: e,
            onRetry: () => ref.invalidate(productsWhereProvider(plannerQuery))),
        data: (products) {
          final lines = planFor(occasion, products, _people);
          final chosen = [
            for (final (i, l) in lines.indexed)
              if (l.product != null && !_skipped!.contains(i)) l,
          ];
          final total = chosen.fold<double>(0, (a, l) => a + l.total);
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpace.page),
                  children: [
                    Text(occasion.description,
                        style: TextStyle(color: colors.muted, height: 1.4)),
                    const SizedBox(height: AppSpace.lg),
                    // How many people it's for: quantities follow.
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.lg, vertical: AppSpace.sm),
                      decoration: AppCard.decoration(context: context),
                      child: Row(
                        children: [
                          Icon(Icons.people_alt_outlined,
                              color: colors.accentStrong),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                              child: Text(tr('People at the puja'),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600))),
                          IconButton(
                            tooltip: tr('Fewer people'),
                            onPressed: _people > 1
                                ? () => setState(() => _people--)
                                : null,
                            icon: const Icon(Icons.remove_rounded),
                          ),
                          SizedBox(
                            width: 28,
                            child: Text(formatCount(_people),
                                key: const ValueKey('planner-people'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: AppText.subtitle,
                                    fontWeight: FontWeight.w700)),
                          ),
                          IconButton(
                            tooltip: tr('More people'),
                            onPressed: _people < 50
                                ? () => setState(() => _people++)
                                : null,
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    Text(tr('What you need'),
                        style: AppText.heading(AppText.subtitle,
                            color: colors.text)),
                    const SizedBox(height: AppSpace.sm),
                    for (final (i, line) in lines.indexed)
                      _PlanRow(
                        line: line,
                        selected: !_skipped!.contains(i),
                        onToggle: line.product == null
                            ? null
                            : (on) => setState(() =>
                                on ? _skipped!.remove(i) : _skipped!.add(i)),
                      ),
                  ],
                ),
              ),
              // The total and the one button.
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(top: BorderSide(color: colors.border)),
                  boxShadow: AppShadow.barOf(context),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.page),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        key: const ValueKey('planner-add-all'),
                        onPressed: chosen.isEmpty || _adding
                            ? null
                            : () => _addAll(lines),
                        child: _adding
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : Text(tr('Add {0} items · {1}',
                                [chosen.length, formatRs(total)])),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  final PlanLine line;
  final bool selected;
  final ValueChanged<bool>? onToggle;

  const _PlanRow(
      {required this.line, required this.selected, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final product = line.product;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onToggle == null ? null : () => onToggle!(!selected),
          child: Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: product != null && selected,
                  onChanged: onToggle == null ? null : (v) => onToggle!(v!),
                ),
                if (product != null) ...[
                  ProductImage(
                      url: product.image,
                      category: product.category,
                      name: product.name,
                      width: 44,
                      height: 44),
                  const SizedBox(width: AppSpace.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line.item.label,
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: selected ? colors.text : colors.muted)),
                      Text(
                          product == null
                              ? tr('Not in the shop right now')
                              : '${product.name} × ${formatCount(line.quantity)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: AppText.small,
                              color: product == null
                                  ? colors.error
                                  : colors.muted)),
                    ],
                  ),
                ),
                if (product != null)
                  Text(formatRs(line.total),
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: selected ? colors.text : colors.muted)),
                const SizedBox(width: AppSpace.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
