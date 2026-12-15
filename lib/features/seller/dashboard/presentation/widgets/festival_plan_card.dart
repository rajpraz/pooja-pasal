import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';

/// One product to get ready for the festival.
class FestivalPlanItem {
  final String productId;
  final String name;
  final int stock;
  final int soldLastYear;
  final int suggestedRestock;

  const FestivalPlanItem(this.productId, this.name, this.stock,
      this.soldLastYear, this.suggestedRestock);
}

class FestivalPlan {
  final String festival;
  final String name;
  final DateTime date;
  final List<FestivalPlanItem> items;

  const FestivalPlan(this.festival, this.name, this.date, this.items);

  static FestivalPlan? fromJson(Object? data) {
    if (data is! Map<String, dynamic>) return null;
    return FestivalPlan(
      data.str('festival'),
      data.str('name'),
      DateTime.tryParse(data.str('date')) ?? DateTime.now(),
      [
        for (final i in (data['items'] as List? ?? const []))
          if (i is Map<String, dynamic>)
            FestivalPlanItem(
                i.str('productId'),
                i.str('name'),
                i.integer('stock'),
                i.integer('soldLastYear'),
                i.integer('suggestedRestock')),
      ],
    );
  }
}

/// The seller's next festival, if one is near (from the API).
final festivalPlanProvider =
    FutureProvider.autoDispose<FestivalPlan?>((ref) async {
  final reply = await ref.watch(apiClientProvider).get('/seller/festival-plan');
  return FestivalPlan.fromJson(reply is Map ? reply['data'] : null);
});

/// "Getting ready for Tihar": stock against last year's festival sales, with
/// a restock button on each line that needs one.
class FestivalPlanCard extends ConsumerWidget {
  final void Function(String productId, int suggested) onRestock;

  const FestivalPlanCard({super.key, required this.onRestock});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(festivalPlanProvider).value;
    if (plan == null || plan.items.isEmpty) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    final days = plan.date.difference(DateTime.now()).inDays + 1;
    return Container(
      key: const ValueKey('festival-plan'),
      margin: const EdgeInsets.only(top: AppSpace.lg),
      decoration: AppCard.decoration(context: context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: AppColors.brand,
                      borderRadius: BorderRadius.circular(AppRadius.sm)),
                  child: PujaGlyphView.onColour(
                      PujaGlyph.forFestival(plan.festival),
                      size: 32),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Getting ready for {0}', [plan.festival]),
                          style: AppText.heading(AppText.subtitle,
                              color: colors.text)),
                      Text(tr('In {0} days · compared with last year', [days]),
                          style: TextStyle(
                              fontSize: AppText.small, color: colors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final item in plan.items.take(5)) ...[
            Divider(height: 1, color: colors.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.md, AppSpace.sm, AppSpace.sm, AppSpace.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                            item.soldLastYear == 0
                                ? tr('{0} in stock · no sales last year',
                                    [formatCount(item.stock)])
                                : tr('{0} in stock · sold {1} last year', [
                                    formatCount(item.stock),
                                    formatCount(item.soldLastYear)
                                  ]),
                            style: TextStyle(
                                fontSize: AppText.small, color: colors.muted)),
                      ],
                    ),
                  ),
                  if (item.suggestedRestock > 0)
                    TextButton(
                      key: ValueKey('plan-restock-${item.productId}'),
                      onPressed: () =>
                          onRestock(item.productId, item.suggestedRestock),
                      child: Text(
                          tr('Add {0}', [formatCount(item.suggestedRestock)])),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpace.sm),
                      child: Icon(Icons.check_circle_rounded,
                          size: 20, color: colors.success),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
