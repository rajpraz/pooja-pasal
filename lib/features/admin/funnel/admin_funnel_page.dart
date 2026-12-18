import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class FunnelReport {
  final Map<String, int> counts;
  final Map<String, double> rates;
  const FunnelReport(this.counts, this.rates);

  factory FunnelReport.fromJson(Map<String, dynamic> m) {
    final rates = m['rates'] is Map<String, dynamic>
        ? m['rates'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return FunnelReport(
      {for (final s in m.objects('steps')) s.str('step'): s.integer('count')},
      {for (final k in rates.keys) k: rates.dbl(k)},
    );
  }
}

final funnelProvider = FutureProvider.autoDispose.family<FunnelReport, int>(
    (ref, days) async => FunnelReport.fromJson(asJsonMap(await ref
        .watch(apiClientProvider)
        .get('/admin/funnel', query: {'days': '$days'}))));

/// Where buyers drop off: product views → cart → checkout → order.
class AdminFunnelPage extends ConsumerStatefulWidget {
  const AdminFunnelPage({super.key});

  @override
  ConsumerState<AdminFunnelPage> createState() => _AdminFunnelPageState();
}

class _AdminFunnelPageState extends ConsumerState<AdminFunnelPage> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final report = ref.watch(funnelProvider(_days));
    final steps = [
      ('view', tr('Viewed a product')),
      ('cart', tr('Added to cart')),
      ('checkout', tr('Opened checkout')),
      ('order', tr('Placed an order')),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(tr('Shopping funnel'))),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.page),
        children: [
          SegmentedButton<int>(
            segments: [
              for (final d in const [7, 30, 90])
                ButtonSegment(value: d, label: Text(tr('{0} days', [d]))),
            ],
            selected: {_days},
            onSelectionChanged: (s) => setState(() => _days = s.first),
          ),
          const SizedBox(height: AppSpace.lg),
          report.when(
            loading: () => const SizedBox(height: 200, child: LoadingView()),
            error: (e, _) => ErrorView(
                title: tr('Could not load the funnel'),
                error: e,
                onRetry: () => ref.invalidate(funnelProvider(_days))),
            data: (r) {
              final top = (r.counts['view'] ?? 0).clamp(1, 1 << 31);
              final rateKeys = [
                'viewToCart',
                'cartToCheckout',
                'checkoutToOrder'
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, (id, label)) in steps.indexed) ...[
                    Row(children: [
                      Expanded(
                          child: Text(label,
                              style: TextStyle(color: colors.text))),
                      Text('${r.counts[id] ?? 0}',
                          key: ValueKey('funnel-$id'),
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: colors.text)),
                    ]),
                    const SizedBox(height: AppSpace.xs),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: LinearProgressIndicator(
                        value: (r.counts[id] ?? 0) / top,
                        minHeight: 14,
                        backgroundColor: colors.border,
                        color: colors.primary,
                      ),
                    ),
                    if (i < rateKeys.length)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                            tr('↓ {0}% continue', [
                              (r.rates[rateKeys[i]] ?? 0).toStringAsFixed(1)
                            ]),
                            style: TextStyle(
                                fontSize: AppText.small, color: colors.muted)),
                      ),
                  ],
                  const SizedBox(height: AppSpace.lg),
                  Text(
                      tr('{0}% of people who viewed a product placed an order.',
                          [(r.rates['viewToOrder'] ?? 0).toStringAsFixed(1)]),
                      style: AppText.heading(16, color: colors.text)),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                      tr('Each person counts once per step per day. The biggest drop shows where to improve first.'),
                      style: TextStyle(color: colors.muted)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
