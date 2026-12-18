import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/open_link.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/domain/order_labels.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/puja_date_info.dart';
import 'package:pooja_pasal/features/payments/presentation/providers/payment_providers.dart';
import 'package:pooja_pasal/features/seller/orders/presentation/widgets/delivery_details_sheet.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/skeleton.dart';

/// Local UI-only filter over the already-loaded `sellerOrdersProvider`
/// stream — a seller's order volume doesn't warrant a request per filter
/// tab.
class _SellerOrderStatusFilter extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? status) => state = status;
}

final _sellerOrderStatusFilterProvider =
    NotifierProvider.autoDispose<_SellerOrderStatusFilter, String?>(
        _SellerOrderStatusFilter.new);

/// Pseudo-status: open orders whose puja date is close or past.
const _dueSoon = 'dueSoon';

const _filterTabs = <String?>[
  null,
  _dueSoon,
  'pending',
  'confirmed',
  'processing',
  'shipped',
  'delivered',
  'cancelled'
];

String _filterLabel(String? status) => switch (status) {
      null => tr('All'),
      _dueSoon => tr('Due soon'),
      _ => orderStatusLabel(status),
    };

bool _matches(PoojaOrder order, String? filter, DateTime today) =>
    switch (filter) {
      null => true,
      _dueSoon => order.urgencyOn(today).needsAttention,
      _ => order.status == filter,
    };

/// Embeddable body (no own Scaffold/AppBar) showing orders that contain at
/// least one of this seller's products, with the ability to advance status
/// or cancel. Status changes, cancellation, and Cash-on-Delivery payment
/// confirmation go through the API (see order_providers.dart and
/// payment_providers.dart), which validates the transition/ownership in
/// `OrderService` and notifies the buyer itself.
///
/// A seller only ever sees their own line items and the buyer's shipping
/// address for fulfillment purposes — the API's seller order endpoints
/// return only that seller's lines of a multi-seller order (and the
/// `item.sellerId == uid` filter below keeps it that way regardless).
class SellerOrdersPage extends ConsumerWidget {
  const SellerOrdersPage({super.key});

  String? _nextStatus(String status) {
    switch (status) {
      case 'pending':
        return 'confirmed';
      case 'confirmed':
        return 'processing';
      case 'processing':
        return 'shipped';
      case 'shipped':
        return 'delivered';
      default:
        return null;
    }
  }

  /// Mirrors the API's seller cancel window (`OrderService`):
  /// pending/confirmed/processing only, never once shipped.
  bool _canCancel(String status) =>
      status == 'pending' || status == 'confirmed' || status == 'processing';

  Future<void> _advanceStatus(
      BuildContext context, WidgetRef ref, PoojaOrder order) async {
    final next = _nextStatus(order.status);
    if (next == null) return;
    try {
      await ref
          .read(orderControllerProvider.notifier)
          .updateStatus(orderId: order.id, status: next);
      if (!context.mounted) return;
      unawaited(HapticFeedback.selectionClick());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(tr('Order marked as {0}',
                [orderStatusLabel(next, pickup: order.isPickup)]))),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e))),
      );
    }
  }

  Future<void> _confirmCancel(
      BuildContext context, WidgetRef ref, PoojaOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Cancel this order?')),
        content: Text(tr(
            'Order #{0} will be cancelled and the buyer notified. This can\'t be undone.',
            [shortOrderId(order.id)])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Keep order'))),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Cancel order'),
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(orderControllerProvider.notifier)
          .cancelOrder(order.id, note: tr('Cancelled by seller'));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Order cancelled'))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  Future<void> _confirmCodPayment(
      BuildContext context, WidgetRef ref, PoojaOrder order) async {
    try {
      await ref
          .read(paymentControllerProvider.notifier)
          .confirmCodPayment(order.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Payment collection confirmed'))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      return Center(child: Text(tr('Not signed in')));
    }
    final ordersAsync = ref.watch(sellerOrdersProvider(uid));
    final isBusy = ref.watch(orderControllerProvider).isLoading ||
        ref.watch(paymentControllerProvider).isLoading;
    final activeFilter = ref.watch(_sellerOrderStatusFilterProvider);

    return ordersAsync.when(
      loading: () => const SingleChildScrollView(
          padding: EdgeInsets.all(AppSpace.page), child: SkeletonList()),
      error: (err, st) => ErrorView(
          title: tr('Could not load orders'),
          error: err,
          onRetry: () => ref.invalidate(sellerOrdersProvider(uid))),
      data: (allOrders) {
        if (allOrders.isEmpty) {
          return EmptyView(
            icon: Icons.receipt_long_outlined,
            title: tr('No orders yet'),
            subtitle: tr('Orders containing your products will show up here.'),
          );
        }

        final today = DateTime.now();
        // Open orders with the nearest puja date come first.
        final orders = urgentFirst(
            allOrders.where((o) => _matches(o, activeFilter, today)).toList());

        return Column(
          children: [
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                scrollDirection: Axis.horizontal,
                itemCount: _filterTabs.length,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpace.sm),
                itemBuilder: (context, index) {
                  final tab = _filterTabs[index];
                  final selected = tab == activeFilter;
                  final count =
                      allOrders.where((o) => _matches(o, tab, today)).length;
                  return ChoiceChip(
                    label: Text('${_filterLabel(tab)} ($count)'),
                    selected: selected,
                    onSelected: (_) => ref
                        .read(_sellerOrderStatusFilterProvider.notifier)
                        .set(tab),
                    selectedColor: AppColors.accent.withValues(alpha: 0.2),
                    labelStyle: TextStyle(
                        color:
                            selected ? AppColors.accentStrong : AppColors.muted,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.normal,
                        fontSize: AppText.small),
                  );
                },
              ),
            ),
            Expanded(
              child: Refreshable(
                  onRefresh: () async {
                    ref.invalidate(sellerOrdersProvider(uid));
                  },
                  child: orders.isEmpty
                      ? EmptyView(
                          icon: Icons.filter_list_off,
                          title: tr('No orders here'),
                          subtitle: tr('Try a different filter.'),
                        )
                      : ListView.builder(
                          // The host page's bottom bar floats over this list.
                          padding: EdgeInsets.fromLTRB(16, 16, 16,
                              16 + MediaQuery.paddingOf(context).bottom),
                          itemCount: orders.length,
                          itemBuilder: (context, index) {
                            final order = orders[index];
                            final myItems = order.items
                                .where((item) => item.sellerId == uid)
                                .toList();
                            // An unpaid Khalti/eSewa order is confirmed by its
                            // payment verification, not by the seller.
                            final awaitingPayment =
                                (order.paymentMethod == 'khalti' ||
                                        order.paymentMethod == 'esewa') &&
                                    order.paymentStatus != 'paid';
                            final next =
                                awaitingPayment && order.status == 'pending'
                                    ? null
                                    : _nextStatus(order.status);
                            final canCancel = _canCancel(order.status);
                            final needsCodConfirmation =
                                order.paymentMethod == 'cod' &&
                                    order.status == 'delivered' &&
                                    order.paymentStatus != 'paid';

                            final part = order.shops.firstOrNull;
                            final collectCash = part != null &&
                                order.paymentMethod == 'cod' &&
                                !part.cashCollected &&
                                order.isOpen;
                            Widget info(IconData icon, String text,
                                    {Color? color, FontWeight? weight}) =>
                                Padding(
                                  padding:
                                      const EdgeInsets.only(top: AppSpace.xs),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(icon,
                                          size: 16,
                                          color: color ?? AppColors.muted),
                                      const SizedBox(width: AppSpace.sm),
                                      Expanded(
                                        child: Text(text,
                                            style: TextStyle(
                                                fontSize: AppText.bodySmall,
                                                fontWeight: weight,
                                                color:
                                                    color ?? AppColors.text)),
                                      ),
                                    ],
                                  ),
                                );

                            return Container(
                              margin:
                                  const EdgeInsets.only(bottom: AppSpace.md),
                              decoration: AppCard.decoration(),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        AppSpace.lg,
                                        AppSpace.lg,
                                        AppSpace.lg,
                                        AppSpace.md),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        // Which order, and where it is.
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                  tr('Order #{0}',
                                                      [shortOrderId(order.id)]),
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: AppColors.text)),
                                            ),
                                            StatusChip(
                                                label: orderStatusLabel(
                                                    order.status,
                                                    pickup: order.isPickup),
                                                color: orderStatusTone(
                                                    order.status)),
                                          ],
                                        ),
                                        const SizedBox(height: AppSpace.sm),
                                        // What to pack.
                                        for (final item in myItems)
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: AppSpace.xxs),
                                            child: Text(
                                                tr('{0} × {1} — Rs.{2}', [
                                                  item.name,
                                                  item.qty,
                                                  amount(item.price * item.qty)
                                                ]),
                                                style: TextStyle(
                                                    fontSize: AppText.body,
                                                    color: AppColors.text)),
                                          ),
                                        const SizedBox(height: AppSpace.xs),
                                        // Where it goes and how it's paid.
                                        if (order.isPickup)
                                          info(Icons.storefront_outlined,
                                              tr('Buyer collects from your shop'),
                                              color: AppColors.accentStrong,
                                              weight: FontWeight.w600)
                                        else
                                          info(
                                              Icons.location_on_outlined,
                                              tr('Ship to: {0}',
                                                  [order.shippingAddress])),
                                        info(
                                            Icons.payments_outlined,
                                            '${paymentMethodLabel(order.paymentMethod)} · '
                                            '${paymentStatusLabel(order.paymentMethod, order.paymentStatus)}'),
                                        if (order.buyerRiskLevel != 'ok')
                                          info(
                                              Icons
                                                  .report_gmailerrorred_rounded,
                                              tr('This buyer refused {0} cash on delivery orders before',
                                                  [order.buyerRefusedCod]),
                                              color:
                                                  order.buyerRiskLevel == 'high'
                                                      ? AppColors.error
                                                      : AppColors.accentStrong,
                                              weight: FontWeight.w600),
                                        if (order.deliverySlot case final slot?)
                                          info(
                                              Icons.schedule_rounded,
                                              tr('Deliver: {0}',
                                                  [deliverySlotLabel(slot)]),
                                              color: AppColors.accentStrong,
                                              weight: FontWeight.w600),
                                        PujaDateInfo(
                                            order: order, today: today),
                                        if (order.isGift)
                                          Container(
                                            key: const ValueKey('seller-gift'),
                                            width: double.infinity,
                                            margin: const EdgeInsets.only(
                                                top: AppSpace.sm),
                                            padding: const EdgeInsets.all(
                                                AppSpace.md),
                                            decoration: BoxDecoration(
                                              color: AppColors.accent
                                                  .withValues(alpha: 0.10),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppRadius.md),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(tr('Gift: leave prices out of the box'),
                                                    style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AppColors
                                                            .accentStrong)),
                                                if (order
                                                    .giftMessage.isNotEmpty)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            top: AppSpace.xs),
                                                    child: Text(
                                                        tr('Put this note in: "{0}"',
                                                            [order.giftMessage]),
                                                        style: TextStyle(
                                                            color: AppColors
                                                                .text)),
                                                  ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  // What the seller gets: the number they care
                                  // about most, given its own band.
                                  if (part?.earning != null || collectCash)
                                    Container(
                                      key: const ValueKey('seller-earning'),
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpace.lg,
                                          vertical: AppSpace.md),
                                      color: AppColors.success
                                          .withValues(alpha: 0.07),
                                      child: Row(
                                        children: [
                                          if (part?.earning case final earning?)
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(tr('You earn'),
                                                      style: TextStyle(
                                                          fontSize:
                                                              AppText.small,
                                                          color:
                                                              AppColors.muted)),
                                                  Text(
                                                      tr('Rs.{0}',
                                                          [amount(earning)]),
                                                      style: TextStyle(
                                                          fontSize:
                                                              AppText.number,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: AppColors
                                                              .success)),
                                                  Text(tr('after commission'),
                                                      style: TextStyle(
                                                          fontSize:
                                                              AppText.caption,
                                                          color:
                                                              AppColors.muted)),
                                                ],
                                              ),
                                            ),
                                          if (collectCash)
                                            Flexible(
                                              child: Text(
                                                  tr('Collect Rs.{0} in cash',
                                                      [amount(part.payable)]),
                                                  textAlign: TextAlign.end,
                                                  style: TextStyle(
                                                      fontSize:
                                                          AppText.bodySmall,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppColors.text)),
                                            ),
                                        ],
                                      ),
                                    ),
                                  // One main action; the rest are quiet.
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        AppSpace.lg,
                                        AppSpace.md,
                                        AppSpace.lg,
                                        AppSpace.sm),
                                    child: Column(
                                      children: [
                                        if (next != null)
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton(
                                              onPressed: isBusy
                                                  ? null
                                                  : () => _advanceStatus(
                                                      context, ref, order),
                                              child: Text(orderAdvanceLabel(
                                                  next,
                                                  pickup: order.isPickup)),
                                            ),
                                          )
                                        else if (needsCodConfirmation)
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton(
                                              onPressed: isBusy
                                                  ? null
                                                  : () => _confirmCodPayment(
                                                      context, ref, order),
                                              child: Text(tr(
                                                  'Confirm Cash Payment Collected')),
                                            ),
                                          ),
                                        Wrap(
                                          children: [
                                            TextButton.icon(
                                              key: ValueKey(
                                                  'packing-slip-${order.id}'),
                                              onPressed: () => openPrintable(
                                                  context,
                                                  ref,
                                                  () => ref
                                                      .read(
                                                          businessDataSourceProvider)
                                                      .packingSlipUrl(
                                                          order.id)),
                                              icon: const Icon(
                                                  Icons.inventory_2_outlined,
                                                  size: 18),
                                              label: Text(tr('Packing slip')),
                                            ),
                                            if (const [
                                              'confirmed',
                                              'processing',
                                              'shipped'
                                            ].contains(
                                                part?.status ?? order.status))
                                              TextButton.icon(
                                                key: ValueKey(
                                                    'tracking-${order.id}'),
                                                onPressed: () =>
                                                    showDeliveryDetailsSheet(
                                                        context,
                                                        ref,
                                                        order,
                                                        part),
                                                icon: const Icon(
                                                    Icons
                                                        .delivery_dining_outlined,
                                                    size: 18),
                                                label: Text(part?.hasTracking ??
                                                        false
                                                    ? tr(
                                                        'Edit delivery details')
                                                    : tr('Delivery details')),
                                              ),
                                            if (part?.billReady ?? false)
                                              TextButton.icon(
                                                onPressed: () => openPrintable(
                                                    context,
                                                    ref,
                                                    () => ref
                                                        .read(
                                                            businessDataSourceProvider)
                                                        .orderBillUrl(
                                                            order.id)),
                                                icon: const Icon(
                                                    Icons.receipt_outlined,
                                                    size: 18),
                                                label: Text(tr('Bill')),
                                              ),
                                            if (canCancel)
                                              TextButton(
                                                onPressed: isBusy
                                                    ? null
                                                    : () => _confirmCancel(
                                                        context, ref, order),
                                                style: TextButton.styleFrom(
                                                    foregroundColor:
                                                        AppColors.error),
                                                child: Text(tr('Cancel Order')),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        )),
            ),
          ],
        );
      },
    );
  }
}
