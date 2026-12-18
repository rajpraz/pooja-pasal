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
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/repeat_orders/monthly_box.dart';
import 'package:pooja_pasal/features/repeat_orders/repeat_order.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// The buyer's repeat orders: pause, resume or delete.
class RepeatOrdersPage extends ConsumerWidget {
  const RepeatOrdersPage({super.key});

  Future<void> _run(
      BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('repeat-delete-confirm'),
        title: Text(tr('Delete this repeat order?')),
        content: Text(tr('It will stop being placed. Your past orders stay.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child:
                  Text(tr('Delete'), style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(repeatOrdersProvider);
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Repeat orders'))),
      body: Refreshable(
          onRefresh: () => ref.refresh(repeatOrdersProvider.future),
          child: orders.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load repeat orders'),
                error: e,
                onRetry: () => ref.invalidate(repeatOrdersProvider)),
            data: (list) => list.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const MonthlyBoxCard(),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(
                                tr('No repeat orders yet. Put items in your cart, then choose "Order these regularly".'),
                                textAlign: TextAlign.center),
                            TextButton(
                                onPressed: () => context.push(RouteNames.cart),
                                child: Text(tr('Go to cart'))),
                          ]),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const MonthlyBoxCard(),
                      for (final order in list)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(frequencyLabel(order.frequency),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                Text(order.itemsLabel),
                                Text(
                                    !order.isActive
                                        ? tr('Paused')
                                        : order.nextDate == null
                                            ? ''
                                            : tr('Next: {0}',
                                                [s.day(order.nextDate!)]),
                                    style: TextStyle(color: AppColors.muted)),
                                if (order.lastError.isNotEmpty)
                                  Text(order.lastError,
                                      style: TextStyle(color: AppColors.error)),
                                Row(children: [
                                  Expanded(
                                    child: Text(
                                        tr('About {0} at today\'s prices',
                                            [s.money(order.itemsTotal)]),
                                        style: TextStyle(
                                            fontSize: AppText.small,
                                            color: AppColors.muted)),
                                  ),
                                  TextButton(
                                    onPressed: () => _run(
                                        context,
                                        () => ref
                                            .read(repeatOrderDataSourceProvider)
                                            .setActive(
                                                order.id, !order.isActive)),
                                    child: Text(order.isActive
                                        ? tr('Pause')
                                        : tr('Resume')),
                                  ),
                                  IconButton(
                                    tooltip: tr('Delete'),
                                    icon: Icon(Icons.delete_outline,
                                        color: AppColors.error),
                                    onPressed: () async {
                                      if (!await _confirmDelete(context)) {
                                        return;
                                      }
                                      if (!context.mounted) return;
                                      await _run(
                                          context,
                                          () => ref
                                              .read(
                                                  repeatOrderDataSourceProvider)
                                              .delete(order.id));
                                    },
                                  ),
                                ]),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          )),
    );
  }
}
