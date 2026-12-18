import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class InsightLine {
  final String name;
  final int count;
  final double money;
  const InsightLine(this.name, this.count, this.money);
}

class SellerInsights {
  final double last30;
  final double previous30;
  final List<InsightLine> bestSellers;
  final List<InsightLine> slowStock;
  final String? festivalName;
  final double festivalThisYear;
  final double festivalLastYear;

  const SellerInsights({
    this.last30 = 0,
    this.previous30 = 0,
    this.bestSellers = const [],
    this.slowStock = const [],
    this.festivalName,
    this.festivalThisYear = 0,
    this.festivalLastYear = 0,
  });

  factory SellerInsights.fromJson(Map<String, dynamic> m) {
    final festival = m['festival'];
    return SellerInsights(
      last30: m.dbl('last30Days'),
      previous30: m.dbl('previous30Days'),
      bestSellers: [
        for (final r in (m['bestSellers'] as List? ?? const []))
          if (r is Map<String, dynamic>)
            InsightLine(r.str('name'), r.integer('units'), r.dbl('revenue')),
      ],
      slowStock: [
        for (final r in (m['slowStock'] as List? ?? const []))
          if (r is Map<String, dynamic>)
            InsightLine(r.str('name'), r.integer('stock'), r.dbl('tiedUp')),
      ],
      festivalName:
          festival is Map<String, dynamic> ? festival.str('name') : null,
      festivalThisYear:
          festival is Map<String, dynamic> ? festival.dbl('thisYear') : 0,
      festivalLastYear:
          festival is Map<String, dynamic> ? festival.dbl('lastYear') : 0,
    );
  }
}

/// "+12%" / "−5%", or null when there's nothing to compare with.
String? changeLabel(double now, double before) {
  if (before <= 0) return null;
  final pct = ((now - before) / before * 100).round();
  return pct >= 0 ? '+$pct%' : '−${pct.abs()}%';
}

final sellerInsightsProvider = FutureProvider.autoDispose<SellerInsights>(
    (ref) async => SellerInsights.fromJson(
        asJsonMap(await ref.watch(apiClientProvider).get('/seller/insights'))));

class SellerInsightsPage extends ConsumerWidget {
  const SellerInsightsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insights = ref.watch(sellerInsightsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Insights'))),
      body: insights.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            title: tr('Could not load insights'),
            error: e,
            onRetry: () => ref.invalidate(sellerInsightsProvider)),
        data: (s) => RefreshIndicator(
          onRefresh: () => ref.refresh(sellerInsightsProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.page),
            children: [
              _Compare(
                key: const ValueKey('insight-30'),
                title: tr('Sales, last 30 days'),
                now: s.last30,
                before: s.previous30,
                beforeLabel: tr('the 30 days before'),
              ),
              if (s.festivalName != null) ...[
                const SizedBox(height: AppSpace.md),
                _Compare(
                  key: const ValueKey('insight-festival'),
                  title: tr('{0}: the 2 weeks before', [s.festivalName]),
                  now: s.festivalThisYear,
                  before: s.festivalLastYear,
                  beforeLabel: tr('last year'),
                ),
              ],
              _Section(
                title: tr('Best sellers (30 days)'),
                empty: tr('No sales in the last 30 days yet.'),
                lines: [
                  for (final l in s.bestSellers)
                    (
                      l.name,
                      tr('{0} sold', [l.count]),
                      'Rs.${amount(l.money)}'
                    ),
                ],
              ),
              _Section(
                title: tr('Not selling'),
                hint: tr(
                    'In stock, but no sales for 60 days. Try a discount or a festival tag.'),
                empty: tr('Everything in stock has sold recently.'),
                lines: [
                  for (final l in s.slowStock)
                    (
                      l.name,
                      tr('{0} in stock', [l.count]),
                      'Rs.${amount(l.money)}'
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Compare extends StatelessWidget {
  final String title;
  final double now;
  final double before;
  final String beforeLabel;
  const _Compare(
      {super.key,
      required this.title,
      required this.now,
      required this.before,
      required this.beforeLabel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final change = changeLabel(now, before);
    final up = now >= before;
    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: AppCard.decoration(context: context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(color: colors.muted)),
        const SizedBox(height: AppSpace.xs),
        Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: AppSpace.sm,
            children: [
              Text('Rs.${amount(now)}',
                  style: AppText.heading(26, color: colors.text)),
              if (change != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(change,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: up ? colors.success : colors.error)),
                ),
            ]),
        Text(tr('Rs.{0} {1}', [amount(before), beforeLabel]),
            style: TextStyle(color: colors.muted, fontSize: AppText.small)),
      ]),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String? hint;
  final String empty;
  final List<(String, String, String)> lines;
  const _Section(
      {required this.title,
      this.hint,
      required this.empty,
      required this.lines});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        if (hint != null)
          Text(hint!,
              style: TextStyle(color: colors.muted, fontSize: AppText.small)),
        const SizedBox(height: AppSpace.sm),
        if (lines.isEmpty)
          Text(empty, style: TextStyle(color: colors.muted))
        else
          for (final (name, detail, money) in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        Text(detail,
                            style: TextStyle(
                                color: colors.muted, fontSize: AppText.small)),
                      ]),
                ),
                Text(money,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
      ]),
    );
  }
}
