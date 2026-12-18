import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/festival.dart';
import 'package:pooja_pasal/features/storefront/presentation/providers/storefront_providers.dart';
import 'package:pooja_pasal/features/storefront/presentation/widgets/festival_tile.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// One festival collection: its banner (admin's photo/colour/tagline) and
/// the products tagged with it, filtered by the API.
class FestivalCollectionPage extends ConsumerWidget {
  final String festival;

  const FestivalCollectionPage({super.key, required this.festival});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The route only carries the name; details come from the festival list.
    final details = ref.watch(festivalByNameProvider(festival)) ??
        Festival(id: '', name: festival);
    final ProductQuery query =
        (category: null, festival: festival, exclude: null, max: null);
    final productsAsync = ref.watch(productsWhereProvider(query));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(details.name)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(festivalsProvider);
          ref.invalidate(productsWhereProvider(query));
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _FestivalHero(festival: details)),
            ...productsAsync.when(
              loading: () => [const SliverFillRemaining(child: LoadingView())],
              error: (err, st) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorView(
                      title: tr('Could not load products'),
                      error: err,
                      onRetry: () =>
                          ref.invalidate(productsWhereProvider(query))),
                ),
              ],
              data: (items) => items.isEmpty
                  ? [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyView(
                          icon: Icons.temple_hindu,
                          title: tr('Nothing here yet'),
                          subtitle:
                              'More items are coming soon for this collection.',
                        ),
                      ),
                    ]
                  : [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        sliver: SliverGrid(
                          gridDelegate: ProductGridDelegate.of(context),
                          delegate: SliverChildBuilderDelegate(
                            (context, i) => ProductCard(product: items[i]),
                            childCount: items.length,
                          ),
                        ),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FestivalHero extends StatelessWidget {
  final Festival festival;

  const _FestivalHero({required this.festival});

  @override
  Widget build(BuildContext context) {
    final color = festival.displayColor;
    return Container(
      margin: const EdgeInsets.all(16),
      height: 130,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, Colors.black, 0.25)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (festival.imageUrl.isNotEmpty)
            CachedNetworkImage(
              imageUrl: festival.imageUrl,
              fit: BoxFit.cover,
              color: Colors.black.withAlpha(100),
              colorBlendMode: BlendMode.darken,
              errorWidget: (_, __, ___) => const SizedBox.shrink(),
            )
          else
            Align(
              alignment: const Alignment(0.88, 0),
              child: PujaGlyphView.onColour(
                  PujaGlyph.forFestival(festival.name),
                  size: 92),
            ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(festival.name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontFamily: AppText.headingFamily,
                        fontFamilyFallback: AppText.headingFallback,
                        fontSize: AppText.headline,
                        fontWeight: FontWeight.bold)),
                if (festival.tagline.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xs),
                  Text(festival.tagline,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: AppText.bodySmall)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Every active festival collection, in admin order.
class AllFestivalCollectionsPage extends ConsumerWidget {
  const AllFestivalCollectionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final festivalsAsync = ref.watch(festivalsProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Festival Collections'))),
      body: festivalsAsync.when(
        loading: () => const LoadingView(),
        error: (err, st) => ErrorView(
            title: tr('Could not load festivals'),
            error: err,
            onRetry: () => ref.invalidate(festivalsProvider)),
        data: (festivals) => festivals.isEmpty
            ? EmptyView(
                icon: Icons.temple_hindu,
                title: tr('No festival collections yet'),
                subtitle: tr('Check back closer to the next festival.'),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(festivalsProvider),
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: festivals.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 1.1,
                  ),
                  itemBuilder: (context, i) =>
                      FestivalTile(festival: festivals[i], large: true),
                ),
              ),
      ),
    );
  }
}
