import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class OrderHistoryPage extends ConsumerWidget {
  const OrderHistoryPage({super.key});

  Color _statusColor(String status) {
    switch (status) {
      case 'confirmed':
      case 'processing':
        return AppColors.khaltiPurple;
      case 'shipped':
        return AppColors.fonepayBlue;
      case 'delivered':
        return AppColors.success;
      case 'cancelled':
      case 'returned':
      case 'refunded':
        return AppColors.error;
      default:
        return AppColors.accent;
    }
  }

  Color _paymentColor(String paymentStatus) {
    switch (paymentStatus) {
      case 'paid':
        return AppColors.success;
      case 'failed':
        return AppColors.error;
      case 'refunded':
      case 'partially_refunded':
        return AppColors.muted;
      default:
        return AppColors.accent;
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      return Scaffold(
          body: Center(child: Text(tr('Please log in to view your orders'))));
    }
    final ordersAsync = ref.watch(buyerOrdersProvider(uid));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('My Orders'))),
      body: Refreshable(
          onRefresh: () async {
            ref.invalidate(buyerOrdersProvider(uid));
          },
          child: ordersAsync.when(
            loading: () => const LoadingView(),
            error: (err, st) => ErrorView(
                title: tr('Could not load orders'),
                error: err,
                onRetry: () => ref.invalidate(buyerOrdersProvider(uid))),
            data: (orders) {
              if (orders.isEmpty) {
                return EmptyView(
                  icon: Icons.receipt_long_outlined,
                  title: tr('No orders yet'),
                  subtitle: tr('Orders you place will show up here.'),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: orders.length,
                itemBuilder: (context, index) {
                  final order = orders[index];
                  final first = order.items.isEmpty ? null : order.items.first;
                  final more = order.items.length - 1;
                  final statusColor = _statusColor(order.status);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: AppColors.surface,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        side: BorderSide(color: AppColors.border),
                      ),
                      child: InkWell(
                        onTap: () => context
                            .push(RouteNames.orderTrackingPath(order.id)),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _Thumbnails(items: order.items),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                            first == null
                                                ? tr('Order #{0}',
                                                    [shortOrderId(order.id)])
                                                : more > 0
                                                    ? tr('{0} + {1} more',
                                                        [first.name, more])
                                                    : first.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: AppText.body,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.text)),
                                        const SizedBox(height: 3),
                                        Text(
                                            '${formatRs(order.totalAmount)} · ${_formatDate(order.createdAt)}',
                                            style: TextStyle(
                                                fontSize: AppText.small,
                                                color: AppColors.muted)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color:
                                          statusColor.withValues(alpha: 0.12),
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.xl),
                                    ),
                                    child: Text(
                                        S.of(context).status(order.status,
                                            pickup: order.isPickup),
                                        style: TextStyle(
                                            color: statusColor,
                                            fontWeight: FontWeight.w600,
                                            fontSize: AppText.small)),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                      tr('Order #{0}',
                                          [shortOrderId(order.id)]),
                                      style: TextStyle(
                                          color: AppColors.muted,
                                          fontSize: AppText.small)),
                                  const Spacer(),
                                  Icon(Icons.circle,
                                      size: 6,
                                      color:
                                          _paymentColor(order.paymentStatus)),
                                  const SizedBox(width: 4),
                                  Text(
                                      _capitalised(trCode(order.paymentStatus)
                                          .replaceAll('_', ' ')),
                                      style: TextStyle(
                                          color: _paymentColor(
                                              order.paymentStatus),
                                          fontSize: AppText.small,
                                          fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          )),
    );
  }
}

/// Up to three item photos, overlapping, so an order is recognisable at a
/// glance.
class _Thumbnails extends StatelessWidget {
  final List<OrderItem> items;

  const _Thumbnails({required this.items});

  @override
  Widget build(BuildContext context) {
    final shown = items.take(3).toList();
    if (shown.isEmpty) {
      return Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Icon(Icons.receipt_long_outlined, color: AppColors.muted),
      );
    }
    return SizedBox(
      width: 52 + (shown.length - 1) * 14,
      height: 52,
      child: Stack(
        children: [
          for (var i = shown.length - 1; i >= 0; i--)
            Positioned(
              left: i * 14.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.surface, width: 2),
                ),
                child: ProductImage(
                  url: shown[i].image,
                  name: shown[i].name,
                  width: 48,
                  height: 48,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _capitalised(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
